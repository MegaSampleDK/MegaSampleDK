#!/usr/bin/env python3
"""Ajusta o volume do FM ao das amostras. uso: fm.py musica-fm.bin saida.bin escala ajuste
A mistura das 8 vozes foi reduzida para caber em 0..255 (escala/127); o FM desce o mesmo tanto nos operadores que soam,
mais o ajuste em dB (medido no BlastEm contra o projeto original da musica)."""
import sys, math
d = open(sys.argv[1], 'rb').read(); mais = round((-20 * math.log10(float(sys.argv[3]) / 127) + float(sys.argv[4])) / .75)
SOAM = [(3,), (3,), (3,), (3,), (1, 3), (1, 2, 3), (1, 2, 3), (0, 1, 2, 3)]      # por algoritmo, na ordem dos operadores 1..4
OP = {0: 0, 8: 1, 4: 2, 12: 3}                                                  # registrador 40+x -> operador
alg = {}; tl = {}; o = bytearray(); p = 0; W = []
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
    assert len(s) <= 224, 'escritas demais num bloco'
    if any(0xb4 <= r <= 0xb6 for a, r, v in s): k |= 128      # avisa a rotina de som: este bloco muda o lado de um canal
    o += bytes([len(s), k]) + b''.join(map(bytes, s))
if len(o) & 1: o += b'\0'
open(sys.argv[2], 'wb').write(o); print(f'FM: {len(W)} tiques, {len(o)/1024:.0f} KB, {mais*.75:.2f} dB para baixo')
