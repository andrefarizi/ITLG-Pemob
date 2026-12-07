# -*- coding: utf-8 -*-
"""Tulis ulang peta slang di lib/features/gyro/brain/gyro_text.dart dari featurize.py.

Jalankan setiap kali SLANG di featurize.py diubah (featurizer Python & Dart HARUS sama).
"""
import os, re, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from featurize import SLANG

path = os.path.join(HERE, '..', '..', 'lib', 'features', 'gyro', 'brain', 'gyro_text.dart')
src = open(path, encoding='utf-8').read()
body = '\n'.join(f"  '{k}': '{v}'," for k, v in sorted(SLANG.items()))
new = re.sub(r'const Map<String, String> gyroSlang = \{.*?\n\};', 'const Map<String, String> gyroSlang = {\n' + body + '\n};', src, flags=re.S)
open(path, 'w', encoding='utf-8', newline='\r\n').write(new.replace('\r\n', '\n'))
print(f'{len(SLANG)} slang ditulis ke {path}')
