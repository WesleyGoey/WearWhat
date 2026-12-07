#!/usr/bin/env python3
"""Curate 30 demo wardrobe PNGs from 3 open-source fashion datasets and upload to Supabase.

Usage:
  python3 scripts/seed_demo_wardrobe.py --fetch
  python3 scripts/seed_demo_wardrobe.py --upload --email anggadj94@gmail.com
"""

from __future__ import annotations

import argparse
import csv
import getpass
import io
import json
import os
import re
import subprocess
import sys
import uuid
from collections import Counter, deque
from pathlib import Path
from typing import Any

from PIL import Image

REPO_ROOT = Path(__file__).resolve().parent.parent
DEFAULT_OUT_DIR = Path(__file__).resolve().parent / "demo_wardrobe"
MANIFEST_NAME = "manifest.json"
DEFAULT_EMAIL = "anggadj94@gmail.com"
MAX_DIM = 512

ASHRAQ_API = (
    "https://datasets-server.huggingface.co/rows"
    "?dataset=ashraq/fashion-product-images-small&config=default&split=train"
    "&offset={offset}&length=100"
)
AAYUSH_API = (
    "https://datasets-server.huggingface.co/rows"
    "?dataset=Aayush672/fashion-image-dataset&config=default&split=train"
    "&offset={offset}&length=100"
)
ALEXEY_CSV = "https://raw.githubusercontent.com/alexeygrigorev/clothing-dataset/master/images.csv"
ALEXEY_IMG = (
    "https://raw.githubusercontent.com/alexeygrigorev/clothing-dataset/master/"
    "images/{image_id}.jpg"
)

# Category quotas per dataset (10 items each -> 30 total)
ASHRAQ_QUOTA = {"top": 3, "bottom": 2, "outer": 2, "shoes": 2, "hat": 1}
AAYUSH_QUOTA = {"top": 3, "bottom": 3, "outer": 2, "shoes": 1, "hat": 1}
ALEXEY_QUOTA = {"top": 2, "bottom": 2, "outer": 2, "shoes": 2, "hat": 2}

ASHRAQ_MAP: dict[str, tuple[str, str]] = {
    "Tshirts": ("top", "tshirt"),
    "Shirts": ("top", "shirt"),
    "Tops": ("top", "blouse"),
    "Sweaters": ("top", "sweater"),
    "Sweatshirts": ("top", "hoodie"),
    "Jeans": ("bottom", "jeans"),
    "Trousers": ("bottom", "trousers"),
    "Track Pants": ("bottom", "trousers"),
    "Shorts": ("bottom", "shorts"),
    "Skirts": ("bottom", "skirt"),
    "Jackets": ("outer", "jacket"),
    "Blazers": ("outer", "blazer"),
    "Casual Shoes": ("shoes", "sneakers"),
    "Sports Shoes": ("shoes", "sneakers"),
    "Formal Shoes": ("shoes", "loafers"),
    "Heels": ("shoes", "loafers"),
    "Sandals": ("shoes", "sandals"),
    "Flip Flops": ("shoes", "sandals"),
    "Caps": ("hat", "cap"),
}

ALEXEY_MAP: dict[str, tuple[str, str]] = {
    "T-Shirt": ("top", "tshirt"),
    "Shirt": ("top", "shirt"),
    "Longsleeve": ("top", "shirt"),
    "Polo": ("top", "polo"),
    "Hoodie": ("top", "hoodie"),
    "Outwear": ("outer", "jacket"),
    "Blazer": ("outer", "blazer"),
    "Pants": ("bottom", "trousers"),
    "Shorts": ("bottom", "shorts"),
    "Skirt": ("bottom", "skirt"),
    "Shoes": ("shoes", "sneakers"),
    "Hat": ("hat", "cap"),
}

AAYUSH_EXCLUDE_RE = re.compile(
    r"\b(watch|watches|sunglasses|glasses|bag|bags|backpack|handbag|tote|clutch|"
    r"wallet|belt|necklace|bracelet|earring|earrings|ring|scarf|tie|socks|"
    r"perfume|cologne|lipstick|makeup|dress|gown|jumpsuit|romper|swimsuit|"
    r"bikini|bra|lingerie|underwear|briefs|boxers|pajama|sleepwear|suit)\b",
    re.IGNORECASE,
)

AAYUSH_RULES: list[tuple[re.Pattern[str], str, str]] = [
    (re.compile(r"\b(bucket hat)\b", re.I), "hat", "bucketHat"),
    (re.compile(r"\b(beanie|knit cap)\b", re.I), "hat", "beanie"),
    (re.compile(r"\b(baseball cap|cap|fedora|hat)\b", re.I), "hat", "cap"),
    (re.compile(r"\b(blazer)\b", re.I), "outer", "blazer"),
    (re.compile(r"\b(cardigan)\b", re.I), "outer", "cardigan"),
    (re.compile(r"\b(trench coat|overcoat|coat|parka)\b", re.I), "outer", "coat"),
    (re.compile(r"\b(jacket|windbreaker|bomber|denim jacket|leather jacket)\b", re.I), "outer", "jacket"),
    (re.compile(r"\b(sneaker|sneakers|trainer|trainers|running shoe)\b", re.I), "shoes", "sneakers"),
    (re.compile(r"\b(loafer|loafers|oxford|brogue|derby|dress shoe)\b", re.I), "shoes", "loafers"),
    (re.compile(r"\b(boot|boots|chelsea boot)\b", re.I), "shoes", "boots"),
    (re.compile(r"\b(sandal|sandals|flip flop|slide)\b", re.I), "shoes", "sandals"),
    (re.compile(r"\b(jeans|denim pants)\b", re.I), "bottom", "jeans"),
    (re.compile(r"\b(chino|chinos|trouser|trousers|slacks|pants|cargo pants|sweatpants|joggers)\b", re.I), "bottom", "trousers"),
    (re.compile(r"\b(shorts|bermuda)\b", re.I), "bottom", "shorts"),
    (re.compile(r"\b(skirt|midi skirt|mini skirt)\b", re.I), "bottom", "skirt"),
    (re.compile(r"\b(hoodie|sweatshirt)\b", re.I), "top", "hoodie"),
    (re.compile(r"\b(sweater|pullover|knitwear|jumper|crewneck)\b", re.I), "top", "sweater"),
    (re.compile(r"\b(polo shirt|polo)\b", re.I), "top", "polo"),
    (re.compile(r"\b(tank top|camisole|sleeveless top)\b", re.I), "top", "tankTop"),
    (re.compile(r"\b(blouse)\b", re.I), "top", "blouse"),
    (re.compile(r"\b(t-shirt|tee shirt|tshirt|tee)\b", re.I), "top", "tshirt"),
    (re.compile(r"\b(shirt|button-down|oxford shirt|flannel shirt|top)\b", re.I), "top", "shirt"),
]


def curl_bytes(url: str, timeout: int = 30) -> bytes:
    """Fetch raw bytes from URL via curl (avoids macOS Python SSL cert issues)."""
    proc = subprocess.run(
        ["curl", "-sSL", "--fail", "--max-time", str(timeout), url],
        capture_output=True,
        check=False,
    )
    if proc.returncode != 0:
        err = proc.stderr.decode("utf-8", errors="replace").strip()
        raise RuntimeError(f"curl failed ({proc.returncode}) for {url}: {err}")
    return proc.stdout


def curl_json(url: str, timeout: int = 30) -> Any:
    """Fetch JSON document via curl."""
    return json.loads(curl_bytes(url, timeout=timeout).decode("utf-8"))


def curl_http(
    method: str,
    url: str,
    headers: dict[str, str],
    body_bytes: bytes | None = None,
    timeout: int = 30,
) -> tuple[int, str]:
    """Perform HTTP request with curl and return (status_code, response_body)."""
    sentinel = "\n__CURL_STATUS__:"
    cmd = ["curl", "-sS", "-X", method, "--max-time", str(timeout)]
    for key, value in headers.items():
        cmd.extend(["-H", f"{key}: {value}"])
    if body_bytes is not None:
        cmd.extend(["--data-binary", "@-"])
    cmd.extend(["-w", f"{sentinel}%{{http_code}}", url])

    proc = subprocess.run(
        cmd,
        input=body_bytes,
        capture_output=True,
        check=False,
    )
    if proc.returncode != 0:
        err = proc.stderr.decode("utf-8", errors="replace").strip()
        raise RuntimeError(f"curl {method} failed ({proc.returncode}): {err}")

    decoded = proc.stdout.decode("utf-8", errors="replace")
    if sentinel not in decoded:
        raise RuntimeError(f"Unexpected curl output for {method} {url}")
    resp_text, code_str = decoded.rsplit(sentinel, 1)
    return int(code_str.strip()), resp_text


def infer_pattern(text: str) -> str:
    lower = text.lower()
    if any(k in lower for k in ("stripe", "striped", "stripes")):
        return "striped"
    if any(k in lower for k in ("plaid", "check", "checked", "tartan", "flannel", "gingham")):
        return "plaid"
    if any(k in lower for k in ("graphic", "printed", "print", "logo", "floral", "pattern")):
        return "graphic"
    return "solid"


def infer_style_tags(subtype: str, text: str) -> list[str]:
    lower = text.lower()
    tags: list[str] = []
    if subtype in ("blazer", "loafers") or "formal" in lower or "tailored" in lower:
        tags.append("formal")
        tags.append("smart")
    elif subtype in ("shirt", "polo", "trousers", "coat", "cardigan") or "smart" in lower:
        tags.append("smart")
        tags.append("casual")
    elif "sport" in lower or "athletic" in lower or "running" in lower:
        tags.append("sporty")
        tags.append("casual")
    elif subtype in ("hoodie", "beanie", "bucketHat") or "street" in lower or "oversized" in lower:
        tags.append("street")
        tags.append("casual")
    else:
        tags.append("casual")
    return list(dict.fromkeys(tags))


def infer_seasons(subtype: str, raw_season: str | None = None) -> list[str]:
    if raw_season:
        s = raw_season.strip().lower()
        if s == "fall":
            return ["autumn", "spring"]
        if s == "winter":
            return ["winter", "autumn"]
        if s == "summer":
            return ["summer", "spring"]
        if s == "spring":
            return ["spring", "summer"]

    if subtype in ("jacket", "coat", "hoodie", "sweater", "cardigan", "beanie", "boots"):
        return ["autumn", "winter", "rainy"]
    if subtype in ("shorts", "sandals", "tankTop", "bucketHat"):
        return ["summer", "spring"]
    return ["spring", "summer", "autumn"]


def _rgb_dist(a: tuple[int, int, int], b: tuple[int, int, int]) -> float:
    return ((a[0] - b[0]) ** 2 + (a[1] - b[1]) ** 2 + (a[2] - b[2]) ** 2) ** 0.5


def _dominant_color_argb(img: Image.Image, center_only: bool = False) -> int:
    target_img = img
    if center_only:
        w, h = img.size
        if w >= 8 and h >= 8:
            target_img = img.crop((w // 4, h // 4, (3 * w) // 4, (3 * h) // 4))
    rgba = target_img.convert("RGBA")
    pixels = rgba.get_flattened_data() if hasattr(rgba, "get_flattened_data") else rgba.getdata()
    bins: Counter[tuple[int, int, int]] = Counter()
    chromatic_bins: Counter[tuple[int, int, int]] = Counter()

    for r, g, b, a in pixels:
        if a < 180:
            continue
        if center_only and r > 240 and g > 240 and b > 240:
            continue
        qr, qg, qb = (r // 16) * 16 + 8, (g // 16) * 16 + 8, (b // 16) * 16 + 8
        key = (min(qr, 255), min(qg, 255), min(qb, 255))
        bins[key] += 1
        if max(r, g, b) - min(r, g, b) > 25:
            chromatic_bins[key] += 1

    target = chromatic_bins if chromatic_bins.total() >= max(20, bins.total() * 0.25) else bins
    if not target:
        return 0xFF6B7280
    r, g, b = target.most_common(1)[0][0]
    return (0xFF << 24) | (r << 16) | (g << 8) | b


def process_to_transparent_png(raw_bytes: bytes) -> tuple[bytes, int, bool]:
    """Convert raw garment image bytes to <=512px RGBA PNG with transparent cutout when safe.

    Returns (png_bytes, dominant_argb, bg_removed).
    """
    img = Image.open(io.BytesIO(raw_bytes)).convert("RGBA")
    w, h = img.size
    if max(w, h) > MAX_DIM:
        scale = MAX_DIM / max(w, h)
        img = img.resize((max(1, int(w * scale)), max(1, int(h * scale))), Image.Resampling.LANCZOS)
        w, h = img.size

    px = img.load()
    # Sample top edge + upper 70% of left/right edges so studio model portraits
    # (whose torso/legs cross the bottom edge) still pass the white-studio check,
    # while cluttered room/floor flat-lays fail and stay un-cutout.
    border_pixels: list[tuple[int, int, int]] = []
    step_x = max(1, w // 40)
    step_y = max(1, h // 40)
    for x in range(0, w, step_x):
        border_pixels.append(px[x, 0][:3])
    for y in range(0, int(h * 0.7), step_y):
        border_pixels.append(px[0, y][:3])
        border_pixels.append(px[w - 1, y][:3])

    rs = sorted(c[0] for c in border_pixels)
    gs = sorted(c[1] for c in border_pixels)
    bs = sorted(c[2] for c in border_pixels)
    mid = len(border_pixels) // 2
    bg_rgb = (rs[mid], gs[mid], bs[mid])
    bg_luma = (bg_rgb[0] + bg_rgb[1] + bg_rgb[2]) / 3.0
    uniform_count = sum(1 for c in border_pixels if _rgb_dist(c, bg_rgb) <= 45)
    uniform_ratio = uniform_count / len(border_pixels) if border_pixels else 0.0

    bg_removed = False
    out_img = img

    if bg_luma >= 215.0 and uniform_ratio >= 0.88:
        thresh = 42.0
        visited = bytearray(w * h)
        bg_mask = bytearray(w * h)
        queue: deque[tuple[int, int]] = deque()

        def try_push(x: int, y: int) -> None:
            idx = y * w + x
            if visited[idx]:
                return
            r, g, b, _ = px[x, y]
            if _rgb_dist((r, g, b), bg_rgb) <= thresh:
                visited[idx] = 1
                bg_mask[idx] = 1
                queue.append((x, y))

        for x in range(w):
            try_push(x, 0)
            try_push(x, h - 1)
        for y in range(h):
            try_push(0, y)
            try_push(w - 1, y)

        while queue:
            cx, cy = queue.popleft()
            for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
                if 0 <= nx < w and 0 <= ny < h:
                    idx = ny * w + nx
                    if not visited[idx]:
                        r, g, b, _ = px[nx, ny]
                        if _rgb_dist((r, g, b), bg_rgb) <= thresh:
                            visited[idx] = 1
                            bg_mask[idx] = 1
                            queue.append((nx, ny))

        total_px = w * h
        opaque_count = total_px - sum(bg_mask)
        opaque_ratio = opaque_count / total_px if total_px else 0.0

        if 0.08 <= opaque_ratio <= 0.95:
            cut = img.copy()
            cpx = cut.load()
            for y in range(h):
                row_off = y * w
                for x in range(w):
                    if bg_mask[row_off + x]:
                        r, g, b, _ = cpx[x, y]
                        cpx[x, y] = (r, g, b, 0)
            bbox = cut.getbbox()
            if bbox:
                cropped = cut.crop(bbox)
                cw, ch = cropped.size
                pad = max(8, int(max(cw, ch) * 0.08))
                canvas = Image.new("RGBA", (cw + pad * 2, ch + pad * 2), (0, 0, 0, 0))
                canvas.paste(cropped, (pad, pad))
                if max(canvas.size) > MAX_DIM:
                    s = MAX_DIM / max(canvas.size)
                    canvas = canvas.resize(
                        (max(1, int(canvas.width * s)), max(1, int(canvas.height * s))),
                        Image.Resampling.LANCZOS,
                    )
                out_img = canvas
                bg_removed = True

    color_argb = _dominant_color_argb(out_img, center_only=not bg_removed)
    buf = io.BytesIO()
    out_img.save(buf, format="PNG", optimize=True)
    return buf.getvalue(), color_argb, bg_removed


def _pick_with_quotas(
    candidates: list[dict[str, Any]],
    quotas: dict[str, int],
    target_total: int = 10,
) -> list[dict[str, Any]]:
    picked: list[dict[str, Any]] = []
    remaining = dict(quotas)
    overflow: list[dict[str, Any]] = []

    for item in candidates:
        cat = item["category"]
        if remaining.get(cat, 0) > 0:
            picked.append(item)
            remaining[cat] -= 1
            if len(picked) >= target_total:
                return picked
        else:
            overflow.append(item)

    for item in overflow:
        if len(picked) >= target_total:
            break
        picked.append(item)
    return picked


def collect_ashraq() -> list[dict[str, Any]]:
    print("Scanning ashraq/fashion-product-images-small...")
    candidates: list[dict[str, Any]] = []
    seen_ids: set[str] = set()
    remaining = dict(ASHRAQ_QUOTA)

    for page in range(25):
        offset = page * 100
        data = curl_json(ASHRAQ_API.format(offset=offset))
        rows = data.get("rows", [])
        if not rows:
            break
        for entry in rows:
            row = entry.get("row", {})
            atype = str(row.get("articleType", ""))
            if atype not in ASHRAQ_MAP:
                continue
            src = (row.get("image") or {}).get("src")
            if not src:
                continue
            sid = str(row.get("id", offset))
            if sid in seen_ids:
                continue
            seen_ids.add(sid)
            cat, sub = ASHRAQ_MAP[atype]
            title = str(row.get("productDisplayName", atype))
            candidates.append(
                {
                    "dataset": "ashraq",
                    "source_id": sid,
                    "title": title,
                    "image_url": src,
                    "category": cat,
                    "subtype": sub,
                    "pattern": infer_pattern(title),
                    "style_tags": infer_style_tags(sub, f"{row.get('usage', '')} {title}"),
                    "seasons": infer_seasons(sub, row.get("season")),
                }
            )
            if remaining.get(cat, 0) > 0:
                remaining[cat] -= 1
        if all(v == 0 for v in remaining.values()):
            break

    return _pick_with_quotas(candidates, ASHRAQ_QUOTA, target_total=10)


def collect_aayush() -> list[dict[str, Any]]:
    print("Scanning Aayush672/fashion-image-dataset...")
    candidates: list[dict[str, Any]] = []
    seen_urls: set[str] = set()
    remaining = dict(AAYUSH_QUOTA)

    for page in range(15):
        offset = page * 100
        data = curl_json(AAYUSH_API.format(offset=offset))
        rows = data.get("rows", [])
        if not rows:
            break
        for idx, entry in enumerate(rows):
            row = entry.get("row", {})
            desc = str(row.get("description", "")).strip()
            src = (row.get("image") or {}).get("src")
            if not desc or not src or src in seen_urls:
                continue
            if AAYUSH_EXCLUDE_RE.search(desc):
                continue

            matched: tuple[str, str] | None = None
            for regex, cat, sub in AAYUSH_RULES:
                if regex.search(desc):
                    matched = (cat, sub)
                    break
            if not matched:
                continue

            seen_urls.add(src)
            cat, sub = matched
            sid = f"{offset + idx}"
            candidates.append(
                {
                    "dataset": "aayush672",
                    "source_id": sid,
                    "title": desc[:100],
                    "image_url": src,
                    "category": cat,
                    "subtype": sub,
                    "pattern": infer_pattern(desc),
                    "style_tags": infer_style_tags(sub, desc),
                    "seasons": infer_seasons(sub),
                }
            )
            if remaining.get(cat, 0) > 0:
                remaining[cat] -= 1
        if all(v == 0 for v in remaining.values()):
            break

    return _pick_with_quotas(candidates, AAYUSH_QUOTA, target_total=10)


def collect_alexey() -> list[dict[str, Any]]:
    print("Scanning alexeygrigorev/clothing-dataset...")
    raw_csv = curl_bytes(ALEXEY_CSV).decode("utf-8")
    reader = csv.DictReader(io.StringIO(raw_csv))

    by_cat: dict[str, list[dict[str, Any]]] = {k: [] for k in ALEXEY_QUOTA}
    seen_senders: dict[str, set[str]] = {k: set() for k in ALEXEY_QUOTA}

    for row in reader:
        if row.get("kids", "False").strip().lower() == "true":
            continue
        label = row.get("label", "").strip()
        if label not in ALEXEY_MAP:
            continue
        cat, sub = ALEXEY_MAP[label]
        sender = row.get("sender_id", "").strip()
        img_id = row.get("image", "").strip()
        if not img_id:
            continue
        # Prefer diverse senders for variety
        if sender and sender in seen_senders[cat] and len(by_cat[cat]) >= 8:
            continue
        seen_senders[cat].add(sender)
        by_cat[cat].append(
            {
                "dataset": "alexey",
                "source_id": img_id,
                "title": f"{label} ({img_id[:8]})",
                "image_url": ALEXEY_IMG.format(image_id=img_id),
                "category": cat,
                "subtype": sub,
                "pattern": "solid",
                "style_tags": infer_style_tags(sub, label),
                "seasons": infer_seasons(sub),
            }
        )

    candidates: list[dict[str, Any]] = []
    # Keep extra candidates per bucket in case any individual image URL fails.
    for cat, quota in ALEXEY_QUOTA.items():
        bucket = by_cat[cat]
        step = max(1, len(bucket) // max(1, quota + 6))
        for i in range(0, len(bucket), step):
            candidates.append(bucket[i])
            if sum(1 for c in candidates if c["category"] == cat) >= quota + 6:
                break

    return candidates


def _download_bucket_with_quota(
    candidates: list[dict[str, Any]],
    quotas: dict[str, int],
    target_total: int = 10,
) -> list[tuple[dict[str, Any], bytes, int, bool]]:
    picked: list[tuple[dict[str, Any], bytes, int, bool]] = []
    remaining = dict(quotas)
    overflow: list[tuple[dict[str, Any], bytes, int, bool]] = []

    for meta in candidates:
        cat = meta["category"]
        if len(picked) >= target_total:
            break
        if remaining.get(cat, 0) <= 0 and len(picked) + len(overflow) >= target_total + 4:
            continue
        try:
            raw_img = curl_bytes(meta["image_url"])
            png_bytes, color_argb, bg_removed = process_to_transparent_png(raw_img)
        except Exception as exc:
            print(f"Skipping {meta['dataset']}/{meta['source_id']}: {exc}")
            continue

        entry = (meta, png_bytes, color_argb, bg_removed)
        if remaining.get(cat, 0) > 0:
            picked.append(entry)
            remaining[cat] -= 1
        else:
            overflow.append(entry)

    for entry in overflow:
        if len(picked) >= target_total:
            break
        picked.append(entry)
    return picked


def fetch_all(out_dir: Path) -> None:
    out_dir.mkdir(parents=True, exist_ok=True)
    batches = [
        _download_bucket_with_quota(collect_ashraq(), ASHRAQ_QUOTA, target_total=10),
        _download_bucket_with_quota(collect_aayush(), AAYUSH_QUOTA, target_total=10),
        _download_bucket_with_quota(collect_alexey(), ALEXEY_QUOTA, target_total=10),
    ]
    downloaded = [entry for batch in batches for entry in batch]

    manifest: list[dict[str, Any]] = []
    for idx, (meta, png_bytes, color_argb, bg_removed) in enumerate(downloaded, start=1):
        item_uuid = str(
            uuid.uuid5(uuid.NAMESPACE_URL, f"wearwhat-demo:{meta['dataset']}:{meta['source_id']}")
        )
        filename = f"{idx:02d}_{meta['dataset']}_{meta['category']}_{meta['subtype']}.png"
        out_path = out_dir / filename
        out_path.write_bytes(png_bytes)

        record = {
            "id": item_uuid,
            "file": filename,
            "dataset": meta["dataset"],
            "source_id": meta["source_id"],
            "title": meta["title"],
            "category": meta["category"],
            "subtype": meta["subtype"],
            "pattern": meta["pattern"],
            "style_tags": meta["style_tags"],
            "color": color_argb,
            "seasons": meta["seasons"],
            "bg_removed": bg_removed,
            "bytes": len(png_bytes),
        }
        manifest.append(record)
        print(
            f"[{idx:02d}/{len(downloaded)}] {filename} "
            f"(bg_removed={bg_removed}, color=0x{color_argb:08X}, {len(png_bytes)//1024}KB)"
        )

    (out_dir / MANIFEST_NAME).write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    print(f"\nSaved {len(manifest)} items to {out_dir / MANIFEST_NAME}")


def load_env_json() -> tuple[str, str]:
    env_path = REPO_ROOT / "env.json"
    if not env_path.exists():
        raise FileNotFoundError(f"Missing {env_path}; cannot resolve Supabase credentials.")
    data = json.loads(env_path.read_text(encoding="utf-8"))
    url = str(data.get("SUPABASE_URL", "")).rstrip("/")
    key = str(data.get("SUPABASE_PUBLISHABLE_KEY", "")).strip()
    if not url or not key:
        raise RuntimeError("env.json must define SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY")
    return url, key


def upload_all(out_dir: Path, email: str) -> None:
    manifest_path = out_dir / MANIFEST_NAME
    if not manifest_path.exists():
        raise FileNotFoundError(
            f"Missing {manifest_path}. Run with --fetch first before --upload."
        )
    manifest: list[dict[str, Any]] = json.loads(manifest_path.read_text(encoding="utf-8"))
    supabase_url, anon_key = load_env_json()

    password = os.environ.get("WEARWHAT_PASSWORD")
    if not password:
        password = getpass.getpass(f"Supabase password for {email}: ")
    if not password:
        raise RuntimeError("Empty password provided; aborting upload.")

    # 1. Authenticate user via Supabase password grant
    auth_payload = json.dumps({"email": email, "password": password}).encode("utf-8")
    status, body = curl_http(
        "POST",
        f"{supabase_url}/auth/v1/token?grant_type=password",
        headers={"apikey": anon_key, "Content-Type": "application/json"},
        body_bytes=auth_payload,
    )
    if status >= 300:
        raise RuntimeError(f"Supabase login failed (HTTP {status}): {body}")
    auth_data = json.loads(body)
    access_token = auth_data["access_token"]
    user_id = auth_data["user"]["id"]
    print(f"Authenticated {email} (user_id={user_id[:8]}...)")

    uploaded = 0
    legacy_mode = False

    for idx, item in enumerate(manifest, start=1):
        png_path = out_dir / item["file"]
        png_bytes = png_path.read_bytes()
        # Scope deterministic UUID per user_id so seeding multiple demo accounts never collides on primary key.
        item_id = str(uuid.uuid5(uuid.NAMESPACE_URL, f"{user_id}:{item['id']}"))
        photo_path = f"{user_id}/{item_id}.png"

        # 2. Upload PNG to private 'clothes' bucket
        st_status, st_body = curl_http(
            "POST",
            f"{supabase_url}/storage/v1/object/clothes/{photo_path}",
            headers={
                "Authorization": f"Bearer {access_token}",
                "apikey": anon_key,
                "Content-Type": "image/png",
                "x-upsert": "true",
            },
            body_bytes=png_bytes,
        )
        if st_status >= 300:
            raise RuntimeError(
                f"Storage upload failed for {item['file']} (HTTP {st_status}): {st_body}"
            )

        # 3. Upsert clothing_items row
        def build_row(legacy: bool) -> dict[str, Any]:
            base = {
                "id": item_id,
                "user_id": user_id,
                "category": item["category"],
                "color": item["color"],
                "seasons": item["seasons"],
                "worn": 0,
                "cooldown": False,
                "photo_path": photo_path,
            }
            if not legacy:
                base["subtype"] = item["subtype"]
                base["pattern"] = item["pattern"]
                base["style_tags"] = item["style_tags"]
            return base

        db_headers = {
            "Authorization": f"Bearer {access_token}",
            "apikey": anon_key,
            "Content-Type": "application/json",
            "Prefer": "resolution=merge-duplicates,return=minimal",
        }
        db_status, db_body = curl_http(
            "POST",
            f"{supabase_url}/rest/v1/clothing_items",
            headers=db_headers,
            body_bytes=json.dumps(build_row(legacy_mode)).encode("utf-8"),
        )
        if db_status == 400 and not legacy_mode and (
            "PGRST204" in db_body
            or any(c in db_body for c in ("subtype", "pattern", "style_tags"))
        ):
            print("Schema missing extended columns; retrying with legacy columns...")
            legacy_mode = True
            db_status, db_body = curl_http(
                "POST",
                f"{supabase_url}/rest/v1/clothing_items",
                headers=db_headers,
                body_bytes=json.dumps(build_row(True)).encode("utf-8"),
            )

        if db_status >= 300:
            raise RuntimeError(
                f"Database insert failed for {item['file']} (HTTP {db_status}): {db_body}"
            )

        uploaded += 1
        print(f"[{idx:02d}/{len(manifest)}] Uploaded {item['file']} -> {photo_path}")

    print(f"\nDone! Seeded {uploaded} clothing items into {email}'s WearWhat wardrobe.")


def main() -> int:
    parser = argparse.ArgumentParser(description="Fetch and seed WearWhat demo wardrobe.")
    parser.add_argument("--fetch", action="store_true", help="Download and process 30 PNGs.")
    parser.add_argument("--upload", action="store_true", help="Upload manifest items to Supabase.")
    parser.add_argument("--email", default=DEFAULT_EMAIL, help="Target Supabase account email.")
    parser.add_argument("--dir", type=Path, default=DEFAULT_OUT_DIR, help="Output directory.")
    args = parser.parse_args()

    if not args.fetch and not args.upload:
        parser.print_help()
        return 1

    if args.fetch:
        fetch_all(args.dir)
    if args.upload:
        upload_all(args.dir, args.email)
    return 0


if __name__ == "__main__":
    sys.exit(main())
