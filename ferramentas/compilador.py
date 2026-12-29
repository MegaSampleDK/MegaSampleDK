#!/usr/bin/env python3
"""Compilador de prova: musica (lista de notas) + amostras -> dados.bin para a ROM de teste.
uso: compilador.py song.txt dados.bin [mix.npy]
Cada (amostra, nota, volume, voz) usada vira uma VARIANTE ja na taxa final, no volume final e com o deslocamento da voz."""
import sys, os, struct, numpy as np
from math import gcd
from scipy.signal import resample_poly
R, BLOCO, TIQ = 13317, 224, 6          # taxa do Timer A do YM2612 (53267/4); amostras por bloco; blocos por linha
VOZES, CANAL0, LINHAS = 8, 6, 64
S, A, N = {}, {}, []
for l in open(sys.argv[1]):
    q = l.split()
    if not q: continue
    if q[0] == 'SMP': S[int(q[1])] = (np.fromfile(os.path.join(os.path.dirname(sys.argv[1]), q[2]), np.int8).astype(np.float64) / 128, int(q[3]))
    elif q[0] == 'AMI': A[int(q[1])] = int(q[3])
    elif q[0] == 'LEN': TOT = int(q[1]) * int(q[2])
    elif q[0] == 'N' and int(q[1]) >= CANAL0: N.append(tuple(map(int, q[1:7])))
GP, GS = (float(x) for x in os.environ.get('GANHOS', '.9,.55').split(','))      # volume das vozes 0-3 e das 4-7
ganho = lambda c, v: v / 127 * GP if c < 4 else GS * 10 ** (-.1 * (15 - min(v, 15)))
deg = lambda g: round(20 * np.log10(g + 1e-6) / 1.5) * 1.5      # volumes em degraus de 1,5 dB: menos variantes
def som(i, n):
    x, r = S[A[i]]; r = int(round(r * 2 ** ((n - 108) / 12))); g = gcd(R, r)
    return resample_poly(x, R // g, r // g)
# 1) eventos por linha; variante = (amostra, nota, volume, voz); guarda ate onde cada uma chega a tocar
linhas = [{} for _ in range(TOT)]; dur = {}; cache = {}
for c in range(VOZES):
    ev = sorted((o * LINHAS + r, n, i, v) for cc, o, r, n, i, v in N if cc - CANAL0 == c)
    ins, vol = None, 127 if c < 4 else 15
    for k, (t, n, i, v) in enumerate(ev):
        if v >= 0: vol = v
        if i >= 0: ins = i
        if n == -1: linhas[t][c] = None; continue
        ch = (ins, n, deg(ganho(c, vol)), c); linhas[t][c] = ch
        fim = next((e[0] for e in ev[k + 1:] if e[1] >= -1), TOT)
        dur[ch] = max(dur.get(ch, 0), (fim - t) * TIQ)
var = {}
for (i, n, d, c), b in dur.items():
    if (i, n) not in cache: cache[i, n] = som(i, n)
    x = cache[i, n][:b * BLOCO] * 10 ** (d / 20); z = -(-len(x) // BLOCO) * BLOCO
    var[i, n, d, c] = np.concatenate([x, np.zeros(z - len(x))])
# 2) toca a musica inteira aqui: e assim que o compilador GARANTE que a soma nunca passa de 0..255
mix = np.zeros((VOZES, TOT * TIQ * BLOCO))
for c in range(VOZES):
    ult = None
    for t in range(TOT):
        if c in linhas[t]: ult = (linhas[t][c], t)
        if ult and ult[0]:
            x = var[ult[0]]; a = (t - ult[1]) * TIQ * BLOCO; p = x[a:a + TIQ * BLOCO]; q = t * TIQ * BLOCO; mix[c, q:q + len(p)] = p
neg = np.maximum(-mix.min(1), 1e-3); total = mix.sum(0); melhor = 0, None
for livre in range(100, 200):          # quanto da faixa fica para o lado de baixo
    d = np.maximum(1, np.floor(livre * neg / neg.sum())).astype(int); e = min(((d - .5) / neg).min(), (250 - d.sum()) / total.max())
    if e > melhor[0]: melhor = e, d
esc, desl = melhor
b8 = {k: np.clip(np.round(x * esc + desl[k[3]]), 0, 255).astype(np.uint8) for k, x in var.items()}
soma = np.zeros(mix.shape[1], int)
for c in range(VOZES): soma += np.clip(np.round(mix[c] * esc + desl[c]), 0, 255).astype(int)
assert soma.min() >= 0 and soma.max() <= 255, 'a soma estoura'
# 3) grava: cabecalho, tabela de variantes, silencio de cada voz, linhas, sons
BASE = int(os.environ.get('BASE', '0x10000'), 0); ids = {k: i + 1 for i, k in enumerate(b8)}
sil = b''.join(bytes([int(desl[c])]) * BLOCO for c in range(VOZES))
lin = bytearray()
for l in linhas:
    lin += struct.pack('>H', sum(1 << c for c in l))
    for c in sorted(l): lin += struct.pack('>H', ids[l[c]] if l[c] else 0)
# cada som e uma corrente de trechos (endereco, blocos, proximo trecho). Bloco de 224 amostras igual a outro ja guardado, ou igual ao
# silencio da voz, nao entra de novo: a corrente aponta para o que ja existe. Os bytes que chegam no DAC sao os mesmos
# ROM maior que 4 MB: os sons ficam em bancos de 512 KB, e nenhum bloco pode ficar metade em cada banco (o trecho e cortado ali)
o_tab = 16; BANCO = 1 << 19; ESPALHA = int(float(os.environ.get('ESPALHA', 0)) * (1 << 20))    # ESPALHA=MB: teste, distribui os sons numa ROM deste tamanho
def corrente(x, c):
    bs = [x[i:i + BLOCO].tobytes() for i in range(0, len(x), BLOCO)]; quieto = bytes([int(desl[c])]) * BLOCO
    while len(bs) > 1 and bs[-1] == quieto: bs.pop()        # o fim em silencio nem precisa existir
    r = []
    for q in bs:
        if q == quieto: r.append(['s', c, 1]); continue
        if q not in onde:
            if bancos and (BASE + o_dad + len(dados)) % BANCO > BANCO - BLOCO: dados.extend(bytes(-(BASE + o_dad + len(dados)) % BANCO))
            onde[q] = len(dados); dados.extend(q)
        if r and r[-1][0] == 'd' and r[-1][1] + r[-1][2] * BLOCO == onde[q]: r[-1][2] += 1
        else: r.append(['d', onde[q], 1])
    return r
bancos = ESPALHA > 0 or os.environ.get('BANCOS') == '1'; o_dad = 0
while True:         # o tamanho da tabela depende de onde os trechos sao cortados: repete ate assentar
    onde = {}; dados = bytearray(); ent = []; cor = []
    for i, (k, x) in enumerate(b8.items()):
        if ESPALHA: dados.extend(bytes(max(0, (i * (ESPALHA - (1 << 17)) // len(b8) - BASE - o_dad - len(dados)) & ~1)))
        cor.append(corrente(x, k[3]))
    livre = len(cor) + 1; mais = []
    for r in cor:
        ent.append(r[0] + [livre if len(r) > 1 else 0])
        for i, q in enumerate(r[1:]): livre += 1; mais.append(q + [livre if i < len(r) - 2 else 0])
    ent += mais; assert len(ent) < 4095, 'trechos demais'
    o_sil = o_tab + 8 * (len(ent) + 1); o_lin = o_sil + len(sil); novo = (o_lin + len(lin) + 1) & ~1; fim = BASE + novo + len(dados)
    if bancos: novo = max(o_dad, (novo + 255) & ~255)
    if fim > 4 << 20 and not bancos: bancos = True; continue
    if novo == o_dad or not bancos: o_dad = novo; break
    o_dad = novo
assert not bancos or BASE + o_dad <= 2 << 20, 'tabela e notas tem que ficar nos primeiros 2 MB'
assert fim <= 32 << 20, 'passou de 32 MB'
open(sys.argv[2].rsplit('.', 1)[0] + '.inc', 'w').write(f'\t.set\tBANCOS, {int(bancos)}\t\t| 1 = ROM maior que 4 MB, com troca de bancos\n')
tab = bytearray(8) + b''.join(struct.pack('>IHH', BASE + (o_sil + e * BLOCO if t == 's' else o_dad + e), n, prox * 8) for t, e, n, prox in ent)
out = struct.pack('>IIHHI', BASE + o_sil, BASE + o_lin, TOT, len(b8), BASE + o_tab) + tab + sil + lin
out += bytes(o_dad - len(out)) + dados; open(sys.argv[2], 'wb').write(out)
sn = 10 * np.log10(total.var() / ((soma - soma.mean()) / esc - (total - total.mean())).var())
print(f'{len(S)} amostras -> {len(b8)} variantes, {len(dados)/1024:.0f} KB de som (seriam {sum(map(len, b8.values()))/1024:.0f}), {len(ent)} trechos, {len(lin)/1024:.1f} KB de notas; musica {mix.shape[1]/R:.1f} s')
if bancos: print(f'com troca de bancos: sons ate {fim / (1 << 20):.1f} MB, em {len({(BASE + (o_sil + e * BLOCO if t == chr(115) else o_dad + e)) >> 19 for t, e, n, p in ent})} bancos')
print(f'escala {esc:.2f} (127 = amostra inteira no DAC)')
print(f'deslocamentos {desl.tolist()} (soma {desl.sum()}); mistura vai de {soma.min()} a {soma.max()}; sinal/ruido {sn:.1f} dB')
if len(sys.argv) > 3: np.save(sys.argv[3], soma.astype(np.uint8))
