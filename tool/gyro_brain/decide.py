# -*- coding: utf-8 -*-
"""Referensi Python untuk keputusan otak Gyro (HARUS sama dengan gyro_brain.dart).

Langkah:
 1. Peringkat intent untuk kalimat utuh (dibatasi peran).
 2. Pecah kalimat di kata penghubung urutan (terus, lalu, habis itu, ...) menjadi
    klausa utama; di tiap klausa buang anak kalimat alasan (soalnya, karena, biar, ...).
 3. Probabilitas akhir = rata-rata (kalimat utuh, inti kalimat) bila inti berbeda.
 4. Kalimat panjang: intent pengisi (sapa, makasih, obrolan, ya/tidak/batal) tidak
    boleh menang bila ada perintah nyata.
 5. Dua perintah: tiap klausa utama yang yakin (≥0,5) dengan intent berbeda.
 6. Ragu: dua teratas berdekatan → minta klarifikasi.
"""
import json, base64, numpy as np
from featurize import features, normalize


class Brain:
    def __init__(self, path):
        m = json.load(open(path))
        self.m = m
        self.labels = m['labels']
        self.roles = m['roles']
        self.V = {k: i for i, k in enumerate(m['vocab'])}
        self.idf = np.array(m['idf'])
        self.W = np.frombuffer(base64.b64decode(m['weightsF16']), dtype='<f2').astype(np.float64).reshape(len(self.labels), len(self.V))
        self.b = np.array(m['bias'])
        self.filler = set(m['filler'])
        self.weak = set(m.get('weak', ['bantuan']))
        self.seq = sorted([c.split(' ') for c in m['seqConnectors']], key=len, reverse=True)
        self.sub = sorted([c.split(' ') for c in m['subConnectors']], key=len, reverse=True)

    def probs(self, text, role):
        idx = [self.V[f] for f in features(text) if f in self.V]
        v = np.zeros(len(self.V))
        for j in idx:
            v[j] = self.idf[j]
        n = np.linalg.norm(v)
        z = self.b.copy()
        if n > 0:
            z = z + self.W @ (v / n)
        out = {}
        allowed = [i for i, l in enumerate(self.labels) if role is None or self.roles[l] in ('all', role)]
        mx = max(z[i] for i in allowed)
        s = sum(np.exp(z[i] - mx) for i in allowed)
        for i in allowed:
            out[self.labels[i]] = float(np.exp(z[i] - mx) / s)
        return out

    @staticmethod
    def _match(toks, i, phrases):
        for ph in phrases:
            if toks[i:i + len(ph)] == ph:
                return len(ph)
        return 0

    def clauses(self, toks):
        """Klausa utama (dipisah penghubung urutan); tiap klausa → (inti, utuh)."""
        mains, cur, i = [], [], 0
        while i < len(toks):
            k = self._match(toks, i, self.seq)
            if k and cur:
                mains.append(cur)
                cur = []
                i += k
                continue
            if k:
                i += k
                continue
            cur.append(toks[i])
            i += 1
        if cur:
            mains.append(cur)
        out = []
        for c in mains:
            core, j = [], 0
            while j < len(c):
                if self._match(c, j, self.sub) and len(core) >= 2:
                    break
                core.append(c[j])
                j += 1
            out.append((core, c))
        return out

    def understand(self, text, role):
        toks = [t for t in normalize(text).split(' ') if t]
        full = self.probs(text, role)
        cl = self.clauses(toks)
        core_text = ' '.join(t for core, _ in cl for t in core)
        if core_text and core_text != ' '.join(toks):
            core = self.probs(core_text, role)
            P = {k: 0.5 * full[k] + 0.5 * core[k] for k in full}
        else:
            P = full
        ranked = sorted(P.items(), key=lambda x: -x[1])
        top = ranked[0]
        if top[0] in self.filler and len(toks) >= 5:
            for k, p in ranked[1:]:
                if k not in self.filler and p >= 0.12:
                    top = (k, p)
                    break
        # "bantuan" terlalu umum: di kalimat panjang yang ragu, utamakan fitur spesifik
        if top[0] in self.weak and len(toks) >= 6 and top[1] < 0.5:
            for k, p in ranked:
                if k != top[0] and k not in self.filler and k not in self.weak and p >= 0.10:
                    top = (k, p)
                    break
        multi = []
        if len(cl) >= 2:
            for core, _ in cl:
                if len(core) < 2:
                    continue
                r = sorted(self.probs(' '.join(core), role).items(), key=lambda x: -x[1])[0]
                if r[0] not in self.filler and r[1] >= 0.5 and (not multi or multi[-1] != r[0]):
                    multi.append(r[0])
            if len(set(multi)) < 2:
                multi = []
        second = next((x for x in ranked if x[0] != top[0]), (None, 0.0))
        ambiguous = (top[1] < 0.55 and top[1] - second[1] < 0.15 and second[0] is not None
                     and top[0] not in self.filler and second[0] not in self.filler)
        # Klarifikasi: sangat ragu (<0,40) → 3 pilihan teratas; ragu dekat → 2 pilihan
        clarify = []
        if not multi:
            options = [top[0]] + [k for k, _ in ranked if k != top[0] and k not in self.filler]
            options = [k for k in options if k not in self.filler and (k not in self.weak or k == top[0])]
            if top[1] < 0.40:
                clarify = options[:3]
            elif ambiguous:
                clarify = [top[0], second[0]]
        return {'intent': top[0], 'p': top[1], 'multi': multi, 'ambiguous': [top[0], second[0]] if ambiguous else [],
                'clarify': clarify}
