// Edge Function: refresh-trends. Minta Gemini (dengan Google Search grounding)
// daftar tren fashion bulan ini, lalu simpan ke tabel public.trends.
//
// Deploy (sekali):
//   supabase secrets set GEMINI_API_KEY=<key> CRON_SECRET=<rahasia-acak>
//   supabase functions deploy refresh-trends --no-verify-jwt
//   (opsional) supabase secrets set GEMINI_MODEL=gemini-3.5-flash
// --no-verify-jwt wajib: header Authorization dipakai untuk CRON_SECRET, bukan JWT.
//
// Jadwal bulanan lewat pg_cron + pg_net (jalankan di SQL Editor, ganti placeholder):
//   select cron.schedule('refresh-trends-monthly', '0 3 1 * *', $$
//     select net.http_post(
//       url := 'https://<project-ref>.supabase.co/functions/v1/refresh-trends',
//       headers := jsonb_build_object('Authorization', 'Bearer <CRON_SECRET>', 'Content-Type', 'application/json'),
//       body := '{}'::jsonb
//     );$$);
// Alternatif: Supabase Dashboard > Edge Functions > Schedules.

import { createClient } from "jsr:@supabase/supabase-js@2";

const GEMINI_MODEL = Deno.env.get("GEMINI_MODEL") ?? "gemini-3.5-flash";
const GEMINI_API_KEY = Deno.env.get("GEMINI_API_KEY") ?? "";
const CRON_SECRET = Deno.env.get("CRON_SECRET") ?? "";

type TrendRow = {
  month: string;
  name: string;
  description: string;
  key_pieces: string[];
  style_tags: string[];
  colors: string[];
  sources: string[];
};

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });

// Bandingkan dua string dengan waktu konstan (hindari timing attack).
function safeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}

function strings(v: unknown, max: number): string[] {
  if (!Array.isArray(v)) return [];
  return v
    .filter((s): s is string => typeof s === "string" && s.trim() !== "")
    .map((s) => s.trim())
    .slice(0, max);
}

// Validasi bentuk JSON dari model. Lempar error bila hasilnya tidak layak disimpan.
function parseTrends(text: string, month: string): TrendRow[] {
  const cleaned = text
    .trim()
    .replace(/^```(?:json)?\s*/i, "")
    .replace(/\s*```$/, "")
    .trim();
  const decoded = JSON.parse(cleaned);
  const list = Array.isArray(decoded) ? decoded : decoded?.trends;
  if (!Array.isArray(list)) throw new Error("Model did not return a trends array");

  const seen = new Set<string>();
  const rows: TrendRow[] = [];
  for (const t of list) {
    if (!t || typeof t.name !== "string") continue;
    const name = t.name.trim().slice(0, 80);
    // Unique (month, name): buang duplikat supaya upsert satu batch tidak gagal.
    if (!name || seen.has(name.toLowerCase())) continue;
    seen.add(name.toLowerCase());
    rows.push({
      month,
      name,
      description: typeof t.description === "string" ? t.description.trim().slice(0, 400) : "",
      key_pieces: strings(t.key_pieces, 6),
      style_tags: strings(t.style_tags, 6).map((s) => s.toLowerCase()),
      colors: strings(t.colors, 5),
      sources: strings(t.sources, 5).filter((u) => /^https?:\/\//.test(u)),
    });
    if (rows.length === 8) break;
  }
  if (rows.length < 3) throw new Error(`Only ${rows.length} valid trends returned`);
  return rows;
}

Deno.serve(async (req) => {
  // Gagal tertutup: tanpa CRON_SECRET, semua permintaan ditolak.
  const auth = req.headers.get("Authorization") ?? "";
  if (!CRON_SECRET || !safeEqual(auth, `Bearer ${CRON_SECRET}`)) {
    return json({ error: "unauthorized" }, 401);
  }
  if (!GEMINI_API_KEY) return json({ error: "GEMINI_API_KEY not set" }, 500);

  const now = new Date();
  const month = `${now.getUTCFullYear()}-${String(now.getUTCMonth() + 1).padStart(2, "0")}-01`;
  const monthLabel = new Intl.DateTimeFormat("en-US", {
    month: "long",
    year: "numeric",
    timeZone: "UTC",
  }).format(now);

  const prompt = `List 6 to 8 fashion aesthetic trends that are popular in ${monthLabel}
(for example dark academia, goth, coquette, skena, emo, quiet luxury, Y2K, gorpcore).
Use Google Search to base this on current sources. Do not invent sources.
Return ONLY JSON, no commentary, in this shape:
{"trends":[{"name":"...","description":"one sentence","key_pieces":["3-4 garments"],
"style_tags":["1-4 lowercase tags chosen ONLY from: casual, sporty, formal, smart_casual, classic, streetwear, minimalist, edgy, grunge, vintage, romantic, feminine, outdoor"],
"colors":["#RRGGBB, 3-4 colours"],"sources":["https://... article URLs"]}]}`;

  // Grounding (tools) tidak bisa dipasangkan dengan responseSchema, jadi JSON di-parse manual.
  const res = await fetch(
    `https://generativelanguage.googleapis.com/v1beta/models/${GEMINI_MODEL}:generateContent`,
    {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "x-goog-api-key": GEMINI_API_KEY,
      },
      body: JSON.stringify({
        contents: [{ parts: [{ text: prompt }] }],
        tools: [{ google_search: {} }],
        generationConfig: { temperature: 0.4 },
      }),
    },
  );
  if (!res.ok) {
    console.error("Gemini failed", res.status, await res.text());
    return json({ error: "Gemini request failed", status: res.status }, 502);
  }

  const data = await res.json();
  const candidate = data?.candidates?.[0];
  const text: string = (candidate?.content?.parts ?? [])
    .map((p: { text?: string }) => p.text ?? "")
    .join("");

  let rows: TrendRow[];
  try {
    rows = parseTrends(text, month);
  } catch (e) {
    console.error("Parse failed", e);
    return json({ error: "Could not parse trends" }, 502);
  }

  // Bila model tidak menyebut sumber, pakai URL grounding (redirect Google) sebagai cadangan.
  const groundingUrls: string[] = (candidate?.groundingMetadata?.groundingChunks ?? [])
    .map((c: { web?: { uri?: string } }) => c.web?.uri)
    .filter((u: unknown): u is string => typeof u === "string")
    .slice(0, 5);
  for (const r of rows) {
    if (r.sources.length === 0) r.sources = groundingUrls;
  }

  const admin = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  );
  const { error } = await admin.from("trends").upsert(rows, {
    onConflict: "month,name",
  });
  if (error) {
    console.error("Upsert failed", error);
    return json({ error: "Could not save trends" }, 500);
  }

  return json({ month, saved: rows.length });
});
