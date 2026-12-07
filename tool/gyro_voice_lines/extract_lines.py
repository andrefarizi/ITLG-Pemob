"""Kumpulkan semua kalimat tetap yang diucapkan Gyro dari kode Dart.

Hasil: assets/gyro/voice_lines/lines.json, berisi daftar
  {"id": "L0001", "text": "Kalimat asli", "say": "[excited] Kalimat asli"}

- Kalimat yang memuat data (nilai, judul tugas, jam) dilewati: di aplikasi,
  bagian itu diganti satu kalimat umum ("cek di layar ya").
- Nama panggilan pengguna ($name, callName) dibuang: "Halo $name!" -> "Halo!".
  Saat diputar, Gyro juga membuang nama pengguna sebelum mencari klipnya.
- Sapaan waktu ($greetTime, $g) dipecah jadi pagi/siang/sore/malam.
- ID tetap: kalimat yang sudah punya ID di lines.json lama memakai ID yang
  sama, jadi audio lama tidak perlu dibuat ulang.

Jalankan:  python tool/gyro_voice_lines/extract_lines.py
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'assets' / 'gyro' / 'voice_lines' / 'lines.json'
SOURCES = [
    *sorted((ROOT / 'lib/features/gyro/adapters').glob('*.dart')),
    *sorted((ROOT / 'lib/features/gyro/agent').glob('*.dart')),
    ROOT / 'lib/features/gyro/gyro_page.dart',
]
SKIP_FILES = {'gyro_speech.dart', 'gyro_eleven.dart', 'gyro_voice_clips.dart', 'gyro_assets.dart'}

# Kalimat umum pengganti bagian yang berisi data (dipakai aplikasi).
FILLERS = [
    'Sudah aku tampilkan di layar ya!',
    'Ini dia, cek di layar ya!',
    'Nah, ketemu! Lihat di layar ya.',
    'Coba cek di layar dulu ya.',
]
GREETS = ['Selamat pagi', 'Selamat siang', 'Selamat sore', 'Selamat malam']

NAME_VARS = re.compile(
    r'\$\{(?:_agent\.)?callName(?:\.split\([^)]*\)\.first)?\}|\$callName\b|\$\{name\}|\$name\b|\$first\b|\$\{first\}'
)
GREET_VARS = re.compile(r'\$\{GyroCommon\.greetingByTime\(\)\}|\$greetTime\b|\$g\b')


def dart_strings(src: str):
    """Hasilkan (isi, mentah?) tiap kelompok literal string yang bersambung."""
    i, n = 0, len(src)
    groups: list[tuple[str, bool]] = []
    last_end = -10
    while i < n:
        c = src[i]
        if src.startswith('//', i):
            j = src.find('\n', i)
            i = n if j < 0 else j
            continue
        if src.startswith('/*', i):
            j = src.find('*/', i + 2)
            i = n if j < 0 else j + 2
            continue
        raw = False
        if c == 'r' and i + 1 < n and src[i + 1] in '\'"' and (i == 0 or not (src[i - 1].isalnum() or src[i - 1] == '_')):
            raw = True
            i += 1
            c = src[i]
        if c in '\'"':
            q = c
            triple = src.startswith(q * 3, i)
            end_q = q * 3 if triple else q
            i += 3 if triple else 1
            buf = []
            while i < n and not src.startswith(end_q, i):
                ch = src[i]
                if ch == '\\' and not raw:
                    buf.append(src[i:i + 2])
                    i += 2
                    continue
                if ch == '$' and not raw and i + 1 < n and src[i + 1] == '{':
                    depth = 0
                    j = i + 1
                    while j < n:
                        if src[j] == '{':
                            depth += 1
                        elif src[j] == '}':
                            depth -= 1
                            if depth == 0:
                                break
                        elif src[j] in '\'"':
                            k = src.find(src[j], j + 1)
                            j = k if k > 0 else j
                        j += 1
                    buf.append(src[i:j + 1])
                    i = j + 1
                    continue
                buf.append(ch)
                i += 1
            i += len(end_q)
            text = ''.join(buf)
            between = src[last_end:i - len(text) - len(end_q) * 2 - (1 if raw else 0)] if last_end >= 0 else 'x'
            if groups and between.strip() == '' and not raw and not groups[-1][1]:
                groups[-1] = (groups[-1][0] + text, False)
            else:
                groups.append((text, raw))
            last_end = i
            continue
        i += 1
    return groups


def unescape(s: str) -> str:
    return (s.replace("\\'", "'").replace('\\"', '"').replace('\\n', '\n')
            .replace('\\$', '$').replace('\\\\', '\\'))


def sentences(text: str):
    text = re.sub(r'\s*\n+\s*', ' ', text).strip()
    return [p.strip() for p in re.split(r'(?<=[.!?…])\s+', text) if p.strip()]


def speechlike(s: str) -> bool:
    if '$' in s or len(s) < 3 or len(s) > 260:
        return False
    if not re.search(r'[.!?…]$', s):
        return False
    if not re.match(r'^[A-ZÀ-ÿ"“(]', s):
        return False
    if re.search(r'[_={}<>\\|]|https?:|\.dart|\[Gyro|::', s):
        return False
    return len(re.findall(r'[A-Za-zÀ-ÿ]+', s)) >= 1


INTERJ = r'(hmm+|nah|wah|aha|oke|ok|siap|yah|eh|hore|yeay|asik|beres|halo|hai|ups|aduh|hehe|hihi)'


def tag_for(s: str) -> str:
    low = s.lower()
    if re.match(r'^(hmph|ih)\b', low):
        return '[pouty]'
    if re.match(r'^(maaf|sayang|yah)\b', low):
        return '[sighs]'
    if re.match(r'^(aduh|ups|hmm+)\b', low):
        return '[thoughtful]'
    if re.match(r'^(hehe|hihi)\b', low):
        return '[giggles]'
    if s.endswith('?'):
        return '[curious]'
    if re.match(r'^(wah|yeay|hore|asik|aha|nah|siap|beres|mantap|hai|halo|selamat|gas)\b', low) or s.endswith('!'):
        return '[excited]'
    if re.search(r'\b(ya|nih|dong|deh|kok|yuk)\b', low):
        return '[playful]'
    return '[cheerfully]'


def expressive(s: str) -> str:
    """Teks ucap yang lebih hidup: tag nada + jeda napas setelah celetukan."""
    t = s
    # "Hmm, bentar ya" -> "Hmm... bentar ya"; "Nah, ketemu!" -> "Nah... ketemu!"
    t = re.sub(rf'^{INTERJ}\s*,\s*', lambda m: m.group(1) + '... ', t, flags=re.I)
    # jeda kecil sebelum ajakan di akhir kalimat panjang: "lalu kirim ya." -> "lalu kirim, ya."
    if len(t.split()) >= 6 and not re.search(r',\s*(ya|yaa|nih|dong)[.!?]$', t):
        t = re.sub(r'\s+(ya|yaa|nih|dong)([.!?])$', lambda m: f', {m.group(1)}{m.group(2)}', t)
    return f'{tag_for(s)} {t}'


def clean_name(s: str) -> str:
    s = NAME_VARS.sub('', s)
    s = re.sub(r'\s+([,!?.])', r'\1', s)
    s = re.sub(r',\s*([!?.])', r'\1', s)
    s = re.sub(r'\(\s*\)', '', s)
    return re.sub(r'\s{2,}', ' ', s).strip()


def main() -> int:
    found: list[str] = []
    for f in SOURCES:
        if not f.exists() or f.name in SKIP_FILES:
            continue
        for text, raw in dart_strings(f.read_text(encoding='utf-8')):
            if raw:
                continue
            t = clean_name(unescape(text))
            variants = [GREET_VARS.sub(g, t) for g in GREETS] if GREET_VARS.search(t) else [t]
            for v in variants:
                for s in sentences(v):
                    s = s.lstrip('"“').rstrip('"”') if s.count('"') == 1 else s
                    if speechlike(s):
                        found.append(s)
    found += FILLERS
    seen, uniq = set(), []
    for s in found:
        k = re.sub(r'[^a-z0-9]+', ' ', s.lower()).strip()
        if k and k not in seen:
            seen.add(k)
            uniq.append(s)

    old = {}
    if OUT.exists():
        for e in json.loads(OUT.read_text(encoding='utf-8')).get('lines', []):
            old[e['text']] = e['id']
    next_n = 1 + max([int(i[1:]) for i in old.values()] or [0])
    lines = []
    for s in uniq:
        lid = old.get(s)
        if lid is None:
            lid = f'L{next_n:04d}'
            next_n += 1
        lines.append({'id': lid, 'text': s, 'say': expressive(s)})
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps({'fillers': FILLERS, 'lines': lines}, ensure_ascii=False, indent=1), encoding='utf-8')
    chars = sum(len(e['say']) for e in lines)
    print(f'{len(lines)} kalimat, {chars} karakter -> {OUT.relative_to(ROOT)}')
    return 0


if __name__ == '__main__':
    sys.exit(main())
