import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sys
from decide import Brain
from long_test2 import BLIND
B = Brain(next((a for a in sys.argv[1:] if a.endswith('.json')), os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'gyro', 'brain', 'intent_model.json')))
ok = amb = 0
for role, t, want in BLIND:
    u = B.understand(t, role)
    ok += u['intent'] == want
    amb += bool(u['ambiguous']) and want in u['ambiguous']
    if u['intent'] != want and '-v' in sys.argv:
        print(f'  x [{role}] {t[:80]} -> {u["intent"]} {u["p"]:.2f} (mau {want}) {"RAGU" if u["ambiguous"] else ""}')
print(f'BUTA: {ok}/{len(BLIND)} = {100*ok/len(BLIND):.1f}%  (+{amb} benar lewat klarifikasi)')
