import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sys
from decide import Brain
from long_test import LONG, STT, MULTI
path = next((a for a in sys.argv[1:] if a.endswith('.json')), os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'gyro', 'brain', 'intent_model.json'))
B = Brain(path)
verbose = '-v' in sys.argv
tot = 0
for name, data in [('PANJANG', LONG), ('STT', STT)]:
    ok = amb = 0
    for role, t, want in data:
        u = B.understand(t, role)
        good = u['intent'] == want or (u['ambiguous'] and want in u['ambiguous'])
        ok += u['intent'] == want
        amb += bool(u['ambiguous'])
        if not good and verbose:
            print(f'  x [{role}] {t[:75]} -> {u["intent"]} {u["p"]:.2f} (mau {want})')
    print(f'{name}: {ok}/{len(data)} = {100*ok/len(data):.1f}%  (ragu: {amb})')
ok = 0
for role, t, want in MULTI:
    u = B.understand(t, role)
    ok += u['multi'] == want
    if u['multi'] != want and verbose:
        print(f'  x MULTI [{role}] {t[:70]} -> {u["multi"]} / {u["intent"]} (mau {want})')
print(f'MULTI: {ok}/{len(MULTI)}')
