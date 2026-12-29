#!/usr/bin/env python3
"""Desenha tudo o que a demo mostra e grava saida/graficos.s (dados) e saida/graficos.h. uso: graficos.py pasta"""
import sys, re, math, struct, numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
S = sys.argv[1]; asm = ['\t.section .rodata']; hdr = []
def cor(r, g, b):       # 0..255 -> 0000BBB0GGG0RRR0
    q = lambda v: min(7, max(0, int(round(v / 255 * 7)))); return q(b) << 9 | q(g) << 5 | q(r) << 1
def mist(a, b, t): return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))
def words(nome, v):
    asm.extend(['\t.even', f'\t.globl {nome}', f'{nome}:']); v = [int(x) & 0xffff for x in v]
    for i in range(0, len(v), 16): asm.append('\t.word ' + ','.join(map(str, v[i:i + 16])))
    hdr.append(f'extern const unsigned short {nome}[{len(v)}];')
def compacta(b):         # LZSS: byte de 8 sinais (1 = copia: 12 bits de distancia-1, 4 de tamanho-3); escolhe o caminho mais curto
    n = len(b); jan = {}; cop = [(0, 0)] * n
    for i in range(n):
        for j in reversed(jan.get(b[i:i + 3], ())):
            if i - j > 4096: break
            l = 3
            while l < 18 and i + l < n and b[j + l] == b[i + l]: l += 1
            if l > cop[i][0] and i + 3 <= n: cop[i] = l, i - j
            if l == 18: break
        jan.setdefault(b[i:i + 3], []).append(i)
    custo = [0] * (n + 1); vai = [1] * n
    for i in range(n - 1, -1, -1):
        custo[i] = 9 + custo[i + 1]
        for l in range(3, cop[i][0] + 1):
            if 17 + custo[i + l] < custo[i]: custo[i] = 17 + custo[i + l]; vai[i] = l
    o = bytearray(); i = 0; k = 8
    while i < n:
        if k == 8: s = len(o); o.append(0); k = 0
        if vai[i] > 1: v = cop[i][1] - 1 << 4 | vai[i] - 3; o[s] |= 1 << k; o += bytes([v >> 8, v & 255])
        else: o.append(b[i])
        i += vai[i]; k += 1
    assert abre(o, n) == b
    return bytes(o)
def abre(z, n):
    o = bytearray(); p = 0
    while len(o) < n:
        s = z[p]; p += 1
        for k in range(8):
            if len(o) >= n: break
            if s >> k & 1:
                v = z[p] << 8 | z[p + 1]; p += 2
                for _ in range((v & 15) + 3): o.append(o[-1 - (v >> 4)])
            else: o.append(z[p]); p += 1
    return bytes(o)
def tiles(img, espelha=True):   # imagem de indices -> blocos sem repeticao + mapa
    h, w = img.shape; ts = []; vis = {}; mapa = []
    for y in range(0, h, 8):
        for x in range(0, w, 8):
            t = img[y:y + 8, x:x + 8]; achou = None
            for f in ((0, 1, 2, 3) if espelha else (0,)):
                u = t[:, ::-1] if f & 1 else t; u = u[::-1] if f & 2 else u
                if u.tobytes() in vis: achou = vis[u.tobytes()] | f << 11; break
            if achou is None: achou = len(ts); vis[t.tobytes()] = achou; ts.append(t.copy())
            mapa.append(achou)
    return ts, mapa
def grava(nome, ts, junto=False):
    v = []
    for t in ts:
        for l in t.astype(int): v += [l[0] << 12 | l[1] << 8 | l[2] << 4 | l[3], l[4] << 12 | l[5] << 8 | l[6] << 4 | l[7]]
    hdr.append(f'#define N_{nome} {len(ts)}')
    if junto: z = compacta(b''.join(int(x).to_bytes(2, 'big') for x in v)); words(nome, struct.unpack(f'>{len(z) + 1 >> 1}H', z + bytes(len(z) & 1)))
    else: words(nome, v)
# ---- letra pequena (font8x8, dominio publico): 1 = sombra, 15 = letra
F = [[int(x, 16) for x in re.findall(r'0x([0-9A-Fa-f]{2})', l)[:8]] for l in open(__file__.rsplit('/', 1)[0] + '/fonte8x8.h' if '/' in __file__ else 'fonte8x8.h') if l.strip().startswith('{ 0x')]
def letra(c): return np.array([[F[ord(c)][y] >> x & 1 for x in range(8)] for y in range(8)], np.uint8)
peq = []
for c in range(32, 96):
    l = letra(chr(c)); t = np.zeros((8, 8), np.uint8); t[1:, 1:] |= l[:-1, :-1]; t[l > 0] = 15; peq.append(t)
grava('g_letra', peq, True)
# ---- letra grande 16x16 com degrade, para o texto que passa (ordem de sprite: coluna por coluna)
gra = []
for c in range(32, 96):
    l = np.kron(letra(chr(c)), np.ones((2, 2), np.uint8)); t = np.zeros((16, 16), np.uint8)
    for dy, dx in ((1, 1),): t[dy:, dx:] |= l[:-dy, :-dx]
    for y in range(16): t[y][l[y] > 0] = 2 + y * 13 // 15
    gra += [t[y:y + 8, x:x + 8] for x in (0, 8) for y in (0, 8)]
grava('g_grande', gra, True)
words('p_neon', [0, 0] + [cor(*mist(mist((255, 255, 255), (60, 240, 255), min(1, i / 5)), (255, 40, 200), max(0, (i - 5) / 8))) for i in range(14)])
# ---- medidores: 0..8 linhas acesas
med = []
for n in range(9):
    t = np.zeros((8, 8), np.uint8); t[:, :7] = 1
    for y in range(8 - n, 8):
        if y % 2 or 1: t[y, :7] = 14
    t[::2, :] = np.where(t[::2, :] == 14, 13, t[::2, :]); med.append(t)
grava('g_med', med, True)
# ---- nomes dos canais nos medidores (S F 1..8), em tres estados: calado, escolhido, escolhido e calado
rot = []
for fundo, frente in ((0, 7), (14, 1), (7, 1)):
    for c in 'SF12345678':
        l = letra(c); t = np.full((8, 8), fundo, np.uint8); t[l > 0] = frente
        rot.append(t)
grava('g_rot', rot, True)
# ---- estrelas e bolas (sprites)
est = []
for r, c in ((0, 15), (1, 9), (1, 15)):
    t = np.zeros((8, 8), np.uint8); t[3, 3] = c
    if r: t[2, 3] = t[4, 3] = t[3, 2] = t[3, 4] = c // 2
    est.append(t)
grava('g_estrela', est, True)
b = np.zeros((16, 16), np.uint8)
for y in range(16):
    for x in range(16):
        dx, dy = x - 7.5, y - 7.5; d = math.hypot(dx, dy)
        if d < 7.8: b[y, x] = max(2, min(15, int(15 - math.hypot(dx + 3, dy + 3) * 1.25)))
grava('g_bola', [b[y:y + 8, x:x + 8] for x in (0, 8) for y in (0, 8)], True)
words('p_bola', [0, 0] + [cor(*mist((110, 0, 40), (255, 200, 60), i / 9) if i < 9 else mist((255, 200, 60), (255, 255, 255), (i - 9) / 4)) for i in range(14)])
# ---- logotipo 320x72 (mapa 40x9)
def fonte(t):
    for f in ('/usr/share/fonts/truetype/google-fonts/ofl/orbitron/Orbitron[wght].ttf', '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'):
        try:
            x = ImageFont.truetype(f, t)
            try: x.set_variation_by_axes([900])
            except Exception: pass
            return x
        except OSError: pass
def logo(txt, tam, inclina=.18):
    f = fonte(tam); im = Image.new('L', (640, 72), 0); d = ImageDraw.Draw(im); bb = d.textbbox((0, 0), txt, font=f)
    d.text((320 - (bb[2] - bb[0]) / 2 - bb[0], 36 - (bb[3] - bb[1]) / 2 - bb[1]), txt, font=f, fill=255)
    im = im.transform(im.size, Image.AFFINE, (1, inclina, -36 * inclina, 0, 1, 0), Image.BICUBIC).crop((160, 0, 480, 72))
    m = np.array(im) > 120; o = np.zeros(m.shape, np.uint8); borda = np.array(im.filter(ImageFilter.MaxFilter(5))) > 120
    som = np.zeros_like(m); som[3:, 3:] = borda[:-3, :-3]; o[som] = 1; o[borda] = 2
    ys = np.nonzero(m.any(1))[0]; a, z = ys[0], ys[-1]
    for y in range(a, z + 1):
        t = (y - a) / (z - a); i = 3 + int(t / .5 * 6) if t < .5 else 9 + int((t - .5) / .5 * 5.99); o[y][m[y]] = min(15, i)
    return o
ts1, m1 = tiles(logo('MEGA BLAST', 41)); ts2, m2 = tiles(logo('MegaSampleDK', 36))
grava('g_logo1', ts1); words('m_logo1', m1); grava('g_logo2', ts2); words('m_logo2', m2)
words('p_logo', [0, cor(20, 0, 50), cor(255, 60, 220)] + [cor(*mist((20, 60, 200), (220, 255, 255), i / 5)) for i in range(6)] + [cor(*mist((90, 0, 120), (255, 180, 80), i / 6)) for i in range(7)])
# ---- estrada: ceu transparente (o degrade vem da cor de fundo), sol listrado, montanhas, chao que anda pela paleta
H, W = 192, 320; r = np.zeros((H, W), np.uint8); hor = 104
for y in range(H):
    for x in range(W):
        if y < hor:
            d = math.hypot(x - 160, y - 72)
            if d < 52 and not (y > 66 and (y - 66) % 9 < (y - 60) // 9): r[y, x] = 1 + min(3, int((y - 20) / 21))
rng = np.random.RandomState(5); alt = np.zeros(W)
for f_, a_ in ((3, 14), (7, 9), (17, 5), (41, 2.5)): alt += a_ * np.sin(np.arange(W) / W * 2 * math.pi * f_ + rng.rand() * 6)
alt = np.abs(alt) * (.35 + np.abs(np.arange(W) - 160) / 160 * 1.1) + 4
for x in range(W):
    t = int(hor - alt[x]); r[t:hor, x] = 5; r[t:t + 2, x] = 6
for y in range(hor, H):
    z = 900 / (y - hor + 5); faixa = int(z * 1.0 * 8 / 9) % 8
    for x in range(W):
        lx = (x - 160) * z / 60; g = abs(lx - round(lx / 4) * 4) < z / 60 * 1.1
        r[y, x] = 15 if g else 7 + faixa
ts, m = tiles(r); grava('g_estrada', ts, True); words('m_estrada', m)
words('p_estrada', [0, cor(255, 230, 80), cor(255, 160, 50), cor(255, 80, 110), cor(255, 30, 150), cor(24, 0, 48), cor(180, 60, 255)] + [0] * 8 + [cor(255, 60, 230)])
# ---- tunel: 14 cores que giram; quatro cantos espelhados
n = np.zeros((H, W), np.uint8)
for y in range(96):
    for x in range(160):
        dx, dy = 159.5 - x, 95.5 - y; d = math.hypot(dx, dy * 1.15); p = 1500 / (d + 5); a = math.atan2(dy, dx) / math.pi * 16
        n[y, x] = 1 if d < 9 else 2 + int(p + (7 if int(a) & 1 else 0)) % 14
n[:96, 160:] = n[:96, :160][:, ::-1]; n[96:] = n[:96][::-1]
ts, m = tiles(n); grava('g_tunel', ts, True); words('m_tunel', m)
for nome, c1, c2 in (('c_tunel1', (255, 40, 200), (20, 0, 90)), ('c_tunel2', (40, 255, 180), (0, 20, 90)), ('c_tunel3', (255, 150, 30), (90, 0, 60))):
    words(nome, [cor(*mist(c2, c1, (math.cos(i / 14 * 2 * math.pi) + 1) / 2 * (.4 + .6 * (1 - min(1, i / 14))))) for i in range(14)] * 2)
# ---- degrades do fundo: 28 faixas de 8 linhas
def grad(nome, cs): words(nome, [cor(*mist(cs[min(len(cs) - 2, int(i / 28 * (len(cs) - 1)))], cs[min(len(cs) - 2, int(i / 28 * (len(cs) - 1))) + 1], (i / 28 * (len(cs) - 1)) % 1)) for i in range(28)])
grad('d_noite', [(0, 0, 30), (30, 0, 80), (90, 0, 110), (20, 0, 50), (0, 0, 0)]); grad('d_por', [(10, 0, 60), (110, 0, 130), (255, 70, 110), (40, 0, 60), (0, 0, 0)])
# ---- cores dos objetos 3D: 8 tons x 2
for nome, a, b_ in (('p_obj1', (10, 40, 110), (150, 255, 255)), ('p_obj2', (90, 20, 0), (255, 255, 150))): words(nome, [0] + [cor(*mist(a, b_, i / 14)) for i in range(15)])
e, d = [], []
for x in range(97):         # tabelas da rotina "pinta" (96 pontos, colunas de 80 linhas)
    a, b = 0xffffffff >> 4 * (x & 7), (0xffffffff << 4 * (7 - (x - 1 & 7))) & 0xffffffff
    e += [a >> 16, a & 0xffff, min(x, 95) // 8 * 320, 0]; d += [b >> 16, b & 0xffff, max(0, x - 1) // 8 * 320, 0]
words('t_esq', e); words('t_dir', d)
words('t_seno', [int(round(16384 * math.sin(i / 1024 * 2 * math.pi))) for i in range(1280)])
# ---- objetos 3D convexos: vertices e faces (indices em sentido unico, normal em 1/64)
def obj(nome, V, raio):
    V = np.array(V, float); V *= raio / np.linalg.norm(V, axis=1).max(); n = len(V); planos = {}
    for i in range(n):
        for j in range(i + 1, n):
            for k in range(j + 1, n):
                N = np.cross(V[j] - V[i], V[k] - V[i]); L = np.linalg.norm(N)
                if L < 1e-6: continue
                N /= L; d = V[i] @ N
                if d < 0: N, d = -N, -d
                if (V @ N < d + 1e-6).all(): planos[tuple(np.round(N, 4) + 0.)] = [q for q in range(n) if abs(V[q] @ N - d) < 1e-6]
    v = [n, len(planos)] + [int(round(c)) for p in V for c in p]
    for N, f in planos.items():
        N = np.array(N); c = V[f].mean(0); u = V[f[0]] - c; u /= np.linalg.norm(u); w = np.cross(N, u)
        f = sorted(f, key=lambda q: math.atan2((V[q] - c) @ w, (V[q] - c) @ u)); v += [int(round(c * 64)) for c in N] + [len(f)] + f
    words(nome, v); return len(planos)
P2 = (1 + 5 ** .5) / 2
print('faces', obj('o_cubocta', [p for a in (-1, 1) for b in (-1, 1) for p in ((a, b, 0), (a, 0, b), (0, a, b))], 100), obj('o_dodeca', [(a, b, c) for a in (-1, 1) for b in (-1, 1) for c in (-1, 1)] + [p for a in (-1 / P2, 1 / P2) for b in (-P2, P2) for p in ((0, a, b), (a, b, 0), (b, 0, a))], 100))
open(S + '/graficos.s', 'w').write('\n'.join(asm) + '\n'); open(S + '/graficos.h', 'w').write('\n'.join(hdr) + '\n')
print(' '.join(f'{h.split()[1][2:]}={h.split()[2]}' for h in hdr if h.startswith('#define')))
if len(sys.argv) > 2:
    P = np.random.RandomState(1).randint(40, 255, (16, 3), np.uint8); P[0] = 0
    Image.fromarray(np.vstack([P[r], P[n], P[logo('MEGA BLAST', 41)], P[logo('MegaSampleDK', 36)]])).save(sys.argv[2])
