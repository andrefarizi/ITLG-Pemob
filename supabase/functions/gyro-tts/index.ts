// Gyro TTS — suara Gyro (ElevenLabs "Omar J") untuk kalimat yang berisi data
// (nilai, jadwal, nama) yang tidak punya klip bawaan di aplikasi.
//
// - Hanya pengguna yang login (JWT Supabase Auth) yang boleh memanggil.
// - Kunci ElevenLabs disimpan sebagai secret ELEVENLABS_API_KEY, tidak pernah
//   ada di APK.
// - Hasil disimpan di bucket privat "gyro-tts": kalimat yang sama tidak
//   memakai credit lagi.
// - Panjang kalimat dibatasi supaya credit tidak bocor.
//
// Permintaan:  POST { "text": "Rata-rata nilai Machine Learning kamu 90,0." }
// Jawaban:     { "audio": "<base64 mp3>", "cached": true|false }
//
// Deploy (kunci ElevenLabs ikut disimpan sebagai secret):
//   npx supabase login
//   powershell -ExecutionPolicy Bypass -File tool/gyro_voice_lines/deploy_gyro_tts.ps1
import { createClient } from 'jsr:@supabase/supabase-js@2';
import { encodeBase64 } from 'jsr:@std/encoding@1/base64';

const VOICE_ID = Deno.env.get('GYRO_VOICE_ID') ?? 'S7IsvAvEoDfui6GSZK3A'; // Omar J
const MODEL = 'eleven_v3';
const BUCKET = 'gyro-tts';
const MAX_CHARS = 300;
/** Versi gaya suara; naikkan bila voice_settings/tag berubah. */
const STYLE = 'v2';

const cors = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
};

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, 'Content-Type': 'application/json' },
  });
}

/** Tag nada ElevenLabs v3, sama dengan tool/gyro_voice_lines/extract_lines.py. */
function tagFor(s: string): string {
  const low = s.toLowerCase();
  if (/^(hmph|ih)\b/.test(low)) return '[pouty]';
  if (/^(maaf|sayang|yah)\b/.test(low)) return '[sighs]';
  if (/^(aduh|ups|hmm+)\b/.test(low)) return '[thoughtful]';
  if (/^(hehe|hihi)\b/.test(low)) return '[giggles]';
  if (s.endsWith('?')) return '[curious]';
  if (/^(wah|yeay|hore|asik|aha|nah|siap|beres|mantap|hai|halo|selamat|gas)\b/.test(low) || s.endsWith('!')) {
    return '[excited]';
  }
  if (/\b(ya|nih|dong|deh|kok|yuk)\b/.test(low)) return '[playful]';
  return '[cheerfully]';
}

const INTERJ = '(hmm+|nah|wah|aha|oke|ok|siap|yah|eh|hore|yeay|asik|beres|halo|hai|ups|aduh|hehe|hihi)';

/**
 * Teks ucap yang lebih hidup, sama dengan expressive() di extract_lines.py:
 * tag nada + jeda napas setelah celetukan ("Nah, ketemu!" → "Nah... ketemu!")
 * dan jeda kecil sebelum "ya/nih/dong" di akhir kalimat panjang.
 */
function expressive(s: string): string {
  let t = s.replace(new RegExp(`^${INTERJ}\\s*,\\s*`, 'i'), (_m, w: string) => `${w}... `);
  if (t.split(/\s+/).length >= 6 && !/,\s*(ya|yaa|nih|dong)[.!?]$/i.test(t)) {
    t = t.replace(/\s+(ya|yaa|nih|dong)([.!?])$/i, (_m, w: string, p: string) => `, ${w}${p}`);
  }
  return `${tagFor(s)} ${t}`;
}

async function sha256(text: string): Promise<string> {
  const d = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(text));
  return Array.from(new Uint8Array(d), (b) => b.toString(16).padStart(2, '0')).join('');
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: cors });
  if (req.method !== 'POST') return json({ error: 'method' }, 405);

  try {
    const url = Deno.env.get('SUPABASE_URL')!;
    const service = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
    const admin = createClient(url, service);

    const body = await req.json().catch(() => ({}));
    const text = String(body?.text ?? '').replace(/\s+/g, ' ').trim();
    if (!text) return json({ error: 'empty' }, 400);
    if (text.length > MAX_CHARS) return json({ error: 'too_long' }, 413);

    const say = expressive(text);
    // STYLE ikut di kunci cache: kalau pengaturan suara berubah, kalimat lama
    // dibuat ulang (bukan memakai hasil lama yang datar).
    const path = `${await sha256(`${STYLE}|${VOICE_ID}|${MODEL}|${say}`)}.mp3`;

    // Cek login dan cek simpanan dijalankan BERSAMAAN (lebih cepat).
    // Kunci anon/publishable juga bisa lolos, jadi pastikan token milik
    // pengguna yang benar-benar login sebelum apa pun dikirim balik.
    const token = (req.headers.get('Authorization') ?? '').replace(/^Bearer\s+/i, '');
    const [auth, hit] = await Promise.all([
      admin.auth.getUser(token),
      admin.storage.from(BUCKET).download(path),
    ]);
    if (!auth.data.user) return json({ error: 'unauthorized' }, 401);

    // 1) Sudah pernah dibuat → ambil dari penyimpanan (tanpa credit).
    if (hit.data) {
      return json({ audio: encodeBase64(new Uint8Array(await hit.data.arrayBuffer())), cached: true });
    }

    // 2) Buat baru di ElevenLabs.
    const apiKey = Deno.env.get('ELEVENLABS_API_KEY');
    if (!apiKey) return json({ error: 'no_key' }, 503);
    const r = await fetch(
      `https://api.elevenlabs.io/v1/text-to-speech/${VOICE_ID}?output_format=mp3_44100_64`,
      {
        method: 'POST',
        headers: { 'xi-api-key': apiKey, 'content-type': 'application/json', accept: 'audio/mpeg' },
        body: JSON.stringify({
          text: say,
          model_id: MODEL,
          language_code: 'id',
          // sama persis dengan klip bawaan (generate_audio.py): Creative +
          // speaker boost, supaya warna dan ekspresinya mirip suara sampel.
          // Kerasnya diturunkan di aplikasi (GyroElevenVoice._liveVolume).
          voice_settings: { stability: 0.0, similarity_boost: 0.8, use_speaker_boost: true },
        }),
      },
    );
    if (!r.ok) {
      const detail = (await r.text()).slice(0, 200);
      const quota = r.status === 401 || r.status === 402 || /quota|credit/i.test(detail);
      return json({ error: quota ? 'quota' : 'tts', status: r.status }, quota ? 429 : 502);
    }
    const audio = new Uint8Array(await r.arrayBuffer());

    // 3) Simpan untuk dipakai lagi (bucket dibuat sendiri bila belum ada).
    //    Dijalankan di latar belakang: suara langsung dikirim tanpa menunggu.
    const save = (async () => {
      let up = await admin.storage.from(BUCKET).upload(path, audio, { contentType: 'audio/mpeg', upsert: true });
      if (up.error && /not found/i.test(up.error.message)) {
        await admin.storage.createBucket(BUCKET, { public: false });
        up = await admin.storage.from(BUCKET).upload(path, audio, { contentType: 'audio/mpeg', upsert: true });
      }
      if (up.error) console.warn('[gyro-tts] simpan gagal:', up.error.message);
    })().catch((e) => console.warn('[gyro-tts] simpan gagal:', e));
    // deno-lint-ignore no-explicit-any
    const runtime = (globalThis as any).EdgeRuntime;
    if (runtime?.waitUntil) runtime.waitUntil(save);
    else await save;

    return json({ audio: encodeBase64(audio), cached: false });
  } catch (e) {
    console.error('[gyro-tts]', e);
    return json({ error: 'server' }, 500);
  }
});
