"""Buat audio semua kalimat Gyro dengan ElevenLabs lalu simpan ke assets.

Kunci API (tidak pernah dicetak) dicari berurutan dari:
  1. variabel lingkungan ELEVENLABS_API_KEY
  2. dart_defines.json  -> "ELEVENLABS_API_KEY"
  3. tool/gyro_voice_lines/elevenlabs_key.txt  (di-.gitignore)

Suara: "Omar J" dari My Voices (ganti dengan --voice-name / --voice-id).
Model: eleven_v3, supaya tag nada seperti [excited] / [curious] ikut dibaca.

Hasil: assets/gyro/voice_lines/<ID>.mp3 dan clips.json (daftar ID yang ada).
Kalimat yang sudah punya mp3 dilewati, jadi aman dijalankan ulang.

Jalankan:
  python tool/gyro_voice_lines/extract_lines.py
  python tool/gyro_voice_lines/generate_audio.py            # semua
  python tool/gyro_voice_lines/generate_audio.py --limit 3  # coba 3 dulu
"""
from __future__ import annotations

import argparse
import getpass
import json
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from concurrent.futures import ThreadPoolExecutor, as_completed
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DIR = ROOT / 'assets' / 'gyro' / 'voice_lines'
LINES = DIR / 'lines.json'
CLIPS = DIR / 'clips.json'
KEY_FILE = Path(__file__).with_name('elevenlabs_key.txt')
API = 'https://api.elevenlabs.io'


def ask_key() -> str:
    for _ in range(3):
        k = getpass.getpass('Tempel kunci ElevenLabs (diawali sk_) lalu Enter (tidak terlihat): ').strip()
        if k.startswith('sk_'):
            break
        print('Itu bukan kunci API: kunci asli diawali "sk_" (yang lain biasanya ID kunci). Coba lagi.')
    else:
        sys.exit('Kunci tidak valid.')
    KEY_FILE.write_text(k + chr(10), encoding='utf-8')
    print(f'Kunci disimpan ke {KEY_FILE.relative_to(ROOT)} (…{k[-4:]}).')
    return k


def api_key() -> str:
    k = os.environ.get('ELEVENLABS_API_KEY', '').strip()
    if k:
        return k
    try:
        k = json.loads((ROOT / 'dart_defines.json').read_text(encoding='utf-8')).get('ELEVENLABS_API_KEY', '')
        if k.strip():
            return k.strip()
    except Exception:
        pass
    if KEY_FILE.exists():
        k = KEY_FILE.read_text(encoding='utf-8').strip()
        if k:
            return k
    sys.exit('Kunci ElevenLabs tidak ditemukan (env ELEVENLABS_API_KEY, dart_defines.json, atau '
             f'{KEY_FILE.relative_to(ROOT)}).')


def request(method: str, url: str, key: str, body: dict | None = None, accept='application/json'):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method)
    req.add_header('xi-api-key', key)
    req.add_header('accept', accept)
    if data is not None:
        req.add_header('content-type', 'application/json')
    with urllib.request.urlopen(req, timeout=90) as r:
        return r.read()


def find_voice(key: str, name: str) -> tuple[str, str]:
    q = urllib.parse.urlencode({'search': name, 'page_size': 30})
    data = json.loads(request('GET', f'{API}/v2/voices?{q}', key))
    voices = data.get('voices', [])
    want = name.lower()
    pick = next((v for v in voices if v.get('name', '').lower().startswith(want)), None) \
        or next((v for v in voices if want in v.get('name', '').lower()), None)
    if not pick:
        names = ', '.join(v.get('name', '?') for v in voices) or '(kosong)'
        sys.exit(f'Suara "{name}" tidak ada di My Voices. Yang ada: {names}')
    return pick['voice_id'], pick['name']


def synth(key: str, voice: str, model: str, text: str, fmt: str, stability: float = 0.0) -> bytes:
    q = urllib.parse.urlencode({'output_format': fmt})
    body = {
        'text': text,
        'model_id': model,
        'language_code': 'id',
        # v3: 0.0 kreatif (paling ekspresif), 0.5 natural, 1.0 stabil.
        'voice_settings': {'stability': stability, 'similarity_boost': 0.8, 'use_speaker_boost': True},
    }
    for attempt in range(4):
        try:
            return request('POST', f'{API}/v1/text-to-speech/{voice}?{q}', key, body, accept='audio/mpeg')
        except urllib.error.HTTPError as e:
            msg = e.read().decode('utf-8', 'replace')[:300]
            if e.code in (429, 500, 502, 503) and attempt < 3:
                time.sleep(4 * (attempt + 1))
                continue
            raise RuntimeError(f'HTTP {e.code}: {msg}') from None
        except urllib.error.URLError as e:
            if attempt < 3:
                time.sleep(3)
                continue
            raise RuntimeError(str(e)) from None
    raise RuntimeError('gagal')


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument('--voice-name', default='Omar J')
    ap.add_argument('--voice-id', default='S7IsvAvEoDfui6GSZK3A', help='Omar J – Very Young Storyteller')
    ap.add_argument('--model', default='eleven_v3')
    ap.add_argument('--format', default='mp3_44100_64')
    ap.add_argument('--limit', type=int, default=0, help='hanya N kalimat pertama yang belum ada')
    ap.add_argument('--workers', type=int, default=2)
    ap.add_argument('--redo', nargs='*', default=[], help='ID yang dibuat ulang')
    ap.add_argument('--ask-key', action='store_true', help='minta kunci lewat terminal lalu simpan')
    ap.add_argument('--stability', type=float, default=0.0, help='v3: 0.0 kreatif, 0.5 natural, 1.0 stabil')
    ap.add_argument('--all', action='store_true', help='buat ulang semua klip')
    a = ap.parse_args()

    key = ask_key() if a.ask_key else api_key()
    print(f'Kunci ElevenLabs: …{key[-4:]}')
    if a.voice_id:
        voice, vname = a.voice_id, a.voice_id
    else:
        voice, vname = find_voice(key, a.voice_name)
    print(f'Suara: {vname}  |  model: {a.model}  |  stability: {a.stability}')

    lines = json.loads(LINES.read_text(encoding='utf-8'))['lines']
    todo = [e for e in lines if a.all or e['id'] in a.redo or not (DIR / f"{e['id']}.mp3").exists()]
    if a.limit:
        todo = todo[: a.limit]
    print(f'{len(todo)} kalimat akan dibuat ({sum(len(e["say"]) for e in todo)} karakter).')

    failed = []

    def job(e):
        audio = synth(key, voice, a.model, e['say'], a.format, a.stability)
        (DIR / f"{e['id']}.mp3").write_bytes(audio)
        return e['id']

    with ThreadPoolExecutor(max_workers=max(1, a.workers)) as ex:
        futs = {ex.submit(job, e): e for e in todo}
        for i, f in enumerate(as_completed(futs), 1):
            e = futs[f]
            try:
                f.result()
                print(f'[{i}/{len(todo)}] {e["id"]} {e["text"][:60]}')
            except Exception as err:  # noqa: BLE001
                failed.append(e['id'])
                print(f'[{i}/{len(todo)}] GAGAL {e["id"]}: {err}')
                if 'HTTP 401' in str(err) or 'quota' in str(err).lower():
                    print('Berhenti: kunci ditolak atau kuota habis.')
                    ex.shutdown(cancel_futures=True)
                    break

    have = sorted(p.stem for p in DIR.glob('L*.mp3'))
    # Klip yang baru dibuat belum dirapikan (polish_audio.py), sisanya tetap.
    redone = {e['id'] for e in todo}
    old = json.loads(CLIPS.read_text(encoding='utf-8')) if CLIPS.exists() else {}
    polished = sorted(set(old.get('polished', [])) - redone)
    CLIPS.write_text(json.dumps({'voice': vname, 'model': a.model, 'clips': have, 'polished': polished},
                                ensure_ascii=False, indent=1), encoding='utf-8')
    size = sum(p.stat().st_size for p in DIR.glob('L*.mp3')) / 1e6
    print(f'Selesai: {len(have)}/{len(lines)} klip ({size:.1f} MB). Gagal: {len(failed)}')
    return 1 if failed else 0


if __name__ == '__main__':
    sys.exit(main())
