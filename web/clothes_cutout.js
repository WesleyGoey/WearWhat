// Cuts one garment out of a photo, inside the browser (the photo is not uploaded).
// shortcut: web only; iOS/Android keep the rectangle crop until they get a native model.
// shortcut: check the segformer model licence before any commercial release.
let segmenter;

function loadSegmenter() {
  segmenter ??= import('https://cdn.jsdelivr.net/npm/@huggingface/transformers@3.8.1')
    .then(({ pipeline }) => pipeline('image-segmentation', 'Xenova/segformer_b2_clothes'))
    .catch((e) => {
      segmenter = undefined; // allow a retry after a failed download
      throw e;
    });
  return segmenter;
}

// Connected pixels of mask that equal `value`, starting from `seeds`.
function flood(mask, w, h, value, seeds, seen) {
  const found = [];
  const push = (i) => {
    if (!seen[i] && mask[i] === value) {
      seen[i] = 1;
      found.push(i);
    }
  };
  seeds.forEach(push);
  for (let n = 0; n < found.length; n++) {
    const i = found[n];
    const x = i % w;
    if (x > 0) push(i - 1);
    if (x < w - 1) push(i + 1);
    if (i >= w) push(i - w);
    if (i < w * (h - 1)) push(i + w);
  }
  return found;
}

// Drops small stray blobs, then fills holes (the model often misses prints and logos).
function cleanMask(mask, w, h) {
  const seen = new Uint8Array(mask.length);
  const blobs = [];
  for (let i = 0; i < mask.length; i++) {
    if (mask[i] && !seen[i]) blobs.push(flood(mask, w, h, 1, [i], seen));
  }
  const largest = blobs.reduce((n, b) => Math.max(n, b.length), 0);
  // 20%: keeps the second shoe of a pair, drops specks.
  for (const b of blobs) if (b.length < largest * 0.2) for (const i of b) mask[i] = 0;

  const border = [];
  for (let x = 0; x < w; x++) border.push(x, w * (h - 1) + x);
  for (let y = 0; y < h; y++) border.push(y * w, y * w + w - 1);
  const outside = new Uint8Array(mask.length);
  flood(mask, w, h, 0, border, outside);
  for (let i = 0; i < mask.length; i++) if (!outside[i]) mask[i] = 1;
}

// bytes: Uint8Array photo; labels: comma-separated model labels.
// Returns PNG bytes (transparent, tightly cropped) or null when the garment is not found.
window.cutoutClothes = async (bytes, labels) => {
  const wanted = labels.split(',');
  const bitmap = await createImageBitmap(new Blob([bytes]));
  const scale = Math.min(1, 1024 / Math.max(bitmap.width, bitmap.height));
  const canvas = document.createElement('canvas');
  canvas.width = Math.round(bitmap.width * scale);
  canvas.height = Math.round(bitmap.height * scale);
  const ctx = canvas.getContext('2d', { willReadFrequently: true });
  ctx.drawImage(bitmap, 0, 0, canvas.width, canvas.height);

  const segment = await loadSegmenter();
  const parts = (await segment(canvas.toDataURL('image/jpeg', 0.92)))
    .filter((p) => wanted.includes(p.label));

  const { width: w, height: h } = canvas;
  const mask = new Uint8Array(w * h);
  for (const p of parts) {
    for (let i = 0; i < mask.length; i++) if (p.mask.data[i] > 127) mask[i] = 1;
  }
  cleanMask(mask, w, h);

  const image = ctx.getImageData(0, 0, w, h);
  let minX = w, minY = h, maxX = -1, maxY = -1, kept = 0;
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      const i = y * w + x;
      image.data[i * 4 + 3] = mask[i] ? 255 : 0;
      if (mask[i]) {
        kept++;
        minX = Math.min(minX, x);
        maxX = Math.max(maxX, x);
        minY = Math.min(minY, y);
        maxY = Math.max(maxY, y);
      }
    }
  }
  if (kept < w * h * 0.02) return null; // nothing, or only specks
  ctx.putImageData(image, 0, 0);

  const cw = maxX - minX + 1;
  const ch = maxY - minY + 1;
  const pad = Math.round(Math.max(cw, ch) * 0.06);
  const out = document.createElement('canvas');
  out.width = cw + pad * 2;
  out.height = ch + pad * 2;
  out.getContext('2d').drawImage(canvas, minX, minY, cw, ch, pad, pad, cw, ch);
  const blob = await new Promise((resolve) => out.toBlob(resolve, 'image/png'));
  return new Uint8Array(await blob.arrayBuffer());
};
