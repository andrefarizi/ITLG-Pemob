import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from decide import Brain
from long_test3 import FINAL
B = Brain(next((a for a in sys.argv[1:] if a.endswith('.json')), os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'gyro', 'brain', 'intent_model.json')))
ok = clar = 0
for role, t, want in FINAL:
    u = B.understand(t, role)
    if u['intent'] == want:
        ok += 1
    elif want in (u.get('clarify') or []):
        clar += 1
    elif '-v' in sys.argv:
        print(f'  x [{role}] {t[:70]} -> {u["intent"]} (mau {want})')
print(f'FINAL: {ok}/{len(FINAL)} = {100 * ok / len(FINAL):.1f}%  (+{clar} lewat klarifikasi)')
