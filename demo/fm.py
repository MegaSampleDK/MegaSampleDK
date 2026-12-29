#!/usr/bin/env python3
"""Ajusta o volume do FM ao das amostras. uso: fm.py musica-fm.bin saida.bin escala ajuste
A mistura das 8 vozes foi reduzida para caber em 0..255 (escala/127); o FM desce o mesmo tanto nos operadores que soam,
mais o ajuste em dB (medido no BlastEm contra o projeto original da musica)."""
import sys, math, struct
d = open(sys.argv[1], 'rb').read(); mais = round((-20 * math.log10(float(sys.argv[3]) / 127) + float(sys.argv[4])) / .75)
SOAM = [(3,), (3,), (3,), (3,), (1, 3), (1, 2, 3), (1, 2, 3), (0, 1, 2, 3)]      # por algoritmo, na ordem dos operadores 1..4
OP = {0: 0, 8: 1, 4: 2, 12: 3}                                                  # registrador 40+x -> operador
alg = {}; tl = {}; o = bytearray(); p = 0; W = []; T = []
while p < len(d):
    n, k = d[p], d[p + 1]; W.append((k, [tuple(d[p + 2 + 3 * i:p + 5 + 3 * i]) for i in range(n)])); p += 2 + 3 * n
for k, w in W:
    for a, r, v in w:
        if 0xb0 <= r < 0xb3: alg[a, r & 3] = v & 7
    s = []
    for a, r, v in w:
        if 0x40 <= r < 0x50 and r & 3 != 3:
            tl[a, r] = v
            if OP[r & 12] in SOAM[alg.get((a, r & 3), 7)]: v = min(127, v + mais)
        s.append((a, r, v))
        if 0xb0 <= r < 0xb3:                # mudou o algoritmo: refaz os volumes ja escritos neste canal
            for x, op in OP.items():
                q = 0x40 + x + (r & 3)
                if (a, q) in tl and not any(y[:2] == (a, q) for y in w[w.index((a, r, v)):]): s.append((a, q, min(127, tl[a, q] + (mais if op in SOAM[v & 7] else 0))))
    assert len(s) <= 120, 'escritas demais num bloco'
    o += bytes([len(s), k]) + b''.join(map(bytes, s)); T.append((k, tuple(s)))
open(sys.argv[2], 'wb').write(o)        # por extenso: e a previsao que o teste usa
# ---- para a ROM: cada registrador vira um numero, blocos vazios seguidos viram um byte, e trechos repetidos da musica
# sao guardados uma vez (LZ77 por tique: o 68000 so troca o ponteiro, nao descompacta nada)
reg = [(p, r) for p in (0, 2) for r in (0xb4, 0xb5, 0xb6)]; reg += sorted({x[:2] for k, s in T for x in s} - set(reg)); num = {x: i for i, x in enumerate(reg)}
assert len(reg) <= 256
tq = []; vaz = 0
for k, s in T + [(1, None)]:
    if not k and not s:
        vaz += 1
        if vaz < 128: continue
    if vaz: tq.append(bytes([127 + vaz])); vaz = 0
    if s is not None and (k or s): tq.append(bytes([len(s), k]) + b''.join(bytes([num[x[:2]], x[2]]) for x in s))
def monta(mini):
    banco = []; onde = {}; tr = []; i = 0
    while i < len(tq):
        m = (0, 0, 0)
        for o in onde.get(tq[i], ()):
            l = 0
            while i + l < len(tq) and o + l < len(banco) and banco[o + l] == tq[i + l]: l += 1
            m = max(m, (sum(map(len, tq[i:i + l])), l, o))
        if m[0] >= mini: tr.append([m[2], m[1]]); i += m[1]
        else:
            if tr and tr[-1][0] + tr[-1][1] == len(banco): tr[-1][1] += 1
            else: tr.append([len(banco), 1])
            onde.setdefault(tq[i], []).append(len(banco)); banco.append(tq[i]); i += 1
    return sum(map(len, banco)) + 4 * len(tr), banco, tr
_, banco, tr = min((monta(m) for m in (4, 5, 6, 8, 10, 12)), key=lambda x: x[0]); pos = [0]
for b in banco: pos.append(pos[-1] + len(b))
assert pos[-1] < 65536
assert [x for o, n in tr for x in banco[o:o + n]] == tq
cab = b''.join(map(bytes, reg)); seg = b''.join(struct.pack('>HH', pos[o], n) for o, n in tr); rom = cab + seg + b''.join(banco)
d = sys.argv[2].rsplit('/', 1)[0]; open(d + '/fm-rom.bin', 'wb').write(rom)
open(d + '/fm.inc', 'w').write(f'\t.set\tFM_TRECHOS, {len(cab)}\n\t.set\tFM_TIQUES, {len(cab) + len(seg)}\n')
print(f'FM: {len(W)} tiques, {mais*.75:.2f} dB para baixo; {len(o)/1024:.0f} KB por extenso, {len(rom)/1024:.0f} KB na ROM ({len(tr)} trechos)')
