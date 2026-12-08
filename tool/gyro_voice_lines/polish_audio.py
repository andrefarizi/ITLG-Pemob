"""Rapikan klip suara Gyro supaya tidak pecah di speaker HP.

Untuk tiap assets/gyro/voice_lines/L*.mp3:
  - buang dengung rendah (< 70 Hz) yang membuat speaker kecil bergetar;
  - samakan kerasnya (loudnorm dua tahap, target -18 LUFS) dengan puncak
    paling tinggi -2 dBTP, jadi tidak ada lagi yang menyentuh 0 dBFS;
  - fade sangat pendek di awal (15 ms) dan akhir (25 ms) supaya tidak "klik";
  - simpan ulang sebagai mp3 mono 44,1 kHz 96 kbps.

Klip yang sudah dirapikan dicatat di clips.json ("polished"), jadi aman
dijalankan ulang. Setelah generate_audio.py membuat klip baru, jalankan
skrip ini lagi.

Butuh ffmpeg di PATH.
Jalankan:  python tool/gyro_voice_lines/polish_audio.py [--force]
"""
from __future__ import annotations

import argparse
import json
import re
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DIR = ROOT / 'assets' / 'gyro' / 'voice_lines'
CLIPS = DIR / 'clips.json'
TARGET_I, TARGET_TP, TARGET_LRA = -18.0, -2.0, 11.0


def run(args: list[str]) -> str:
    p = subprocess.run(args, capture_output=True, text=True, encoding='utf-8', errors='replace')
    if p.returncode != 0:
        raise RuntimeError(p.stderr[-400:])
    return p.stderr


def duration(path: Path) -> float:
    out = subprocess.run(['ffprobe', '-v', 'error', '-show_entries', 'format=duration', '-of', 'csv=p=0', str(path)],
                         capture_output=True, text=True).stdout
    return float(out.strip() or 0)


def polish(path: Path) -> str:
    pre = 'highpass=f=70'
    norm = f'loudnorm=I={TARGET_I}:TP={TARGET_TP}:LRA={TARGET_LRA}'
    log = run(['ffmpeg', '-hide_banner', '-nostats', '-i', str(path), '-af', f'{pre},{norm}:print_format=json',
               '-f', 'null', '-'])
    m = json.loads(re.search(r'\{[^{}]*"input_i"[^{}]*\}', log, re.S).group(0))
    measured = (f":measured_I={m['input_i']}:measured_TP={m['input_tp']}:measured_LRA={m['input_lra']}"
                f":measured_thresh={m['input_thresh']}:offset={m['target_offset']}:linear=true")
    d = duration(path)
    fade_out = max(0.0, d - 0.025)
    chain = f'{pre},{norm}{measured},afade=t=in:d=0.015,afade=t=out:st={fade_out:.3f}:d=0.025'
    with tempfile.NamedTemporaryFile(suffix='.mp3', delete=False, dir=DIR) as tmp:
        out = Path(tmp.name)
    try:
        run(['ffmpeg', '-hide_banner', '-nostats', '-y', '-i', str(path), '-af', chain,
             '-ar', '44100', '-ac', '1', '-c:a', 'libmp3lame', '-b:a', '96k', str(out)])
        out.replace(path)
    finally:
        out.unlink(missing_ok=True)
    return path.stem


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument('--force', action='store_true', help='rapikan ulang semua klip')
    ap.add_argument('--workers', type=int, default=4)
    a = ap.parse_args()

    data = json.loads(CLIPS.read_text(encoding='utf-8')) if CLIPS.exists() else {}
    done = set() if a.force else set(data.get('polished', []))
    todo = [p for p in sorted(DIR.glob('L*.mp3')) if p.stem not in done]
    print(f'{len(todo)} klip akan dirapikan.')
    failed = []
    with ThreadPoolExecutor(max_workers=max(1, a.workers)) as ex:
        for p, res in zip(todo, ex.map(lambda p: _safe(p), todo)):
            if res is None:
                failed.append(p.stem)
            else:
                done.add(res)
    data['polished'] = sorted(done)
    CLIPS.write_text(json.dumps(data, ensure_ascii=False, indent=1), encoding='utf-8')
    print(f'Selesai: {len(todo) - len(failed)} dirapikan, gagal: {failed or 0}')
    return 1 if failed else 0


def _safe(p: Path):
    try:
        return polish(p)
    except Exception as e:  # noqa: BLE001
        print(f'GAGAL {p.stem}: {e}')
        return None


if __name__ == '__main__':
    sys.exit(main())
