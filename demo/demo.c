// MegaSampleDK, demo: video de jogo (3D, DMA cheio, sprites, interrupcao de linha) com 8 amostras + FM tocando junto.
// Regra da casa: o laco principal so desenha na RAM; quem fala com o VDP e a interrupcao de quadro, que depois do DMA toca o som.
typedef unsigned char u8; typedef unsigned short u16; typedef unsigned long u32; typedef short s16; typedef long s32;
#include "graficos.h"
extern const u16 g_letra[], o_cubocta[];
#define VDP_D (*(volatile u16*)0xC00000)
#define VDP_C (*(volatile u16*)0xC00004)
#define VDP_L (*(volatile u32*)0xC00004)
#define VDP_HV (*(volatile u16*)0xC00008)
#define EVENTO (*(volatile u16*)0xFFFF8150)
#define LINHA  (*(volatile s16*)0xFFFF8152)
#define MUDO   (*(volatile u16*)0xFFFF8156)     // canais calados: bits 0-7 amostras, 8-12 FM
#define TODOS  0x1FFF
#define PAD    (*(volatile u8*)0xA10003)
extern void msdk_comeca(void), msdk_som(void), limpa_fb(void*);
const u16 *volatile hint_ptr;

// ---- contas de 16 bits (o 68000 nao tem as de 32)
static inline __attribute__((always_inline)) s32 mul(s16 a, s16 b) { s32 r = a; asm("muls.w %1,%0" : "+d"(r) : "dmi"(b) : "cc"); return r; }
static inline __attribute__((always_inline)) s16 divi(s32 a, s16 b) { asm("divs.w %1,%0" : "+d"(a) : "dmi"(b) : "cc"); return (s16)a; }
#define SEN(a) ((s16)t_seno[(a) & 1023])
#define COS(a) ((s16)t_seno[((a) & 1023) + 256])
static inline s16 q14(s32 v) { return (s16)((v << 2) >> 16); }

// ---- VRAM (em blocos de 8x8)
enum { V_LETRA = 1, V_MED = 65, V_EST = 74, V_BOLA = 77, V_GRANDE = 96, V_FB = 352, V_LOGO = 544, V_ESTR = 720, V_TUNEL = 1230, V_ROT = 1454,
       PL_A = 0xC000, PL_W = 0xD000, PL_B = 0xE000, SPR = 0xF000, HSC = 0xF400 };
_Static_assert(N_g_logo1 <= V_ESTR - V_LOGO && N_g_logo2 <= V_ESTR - V_LOGO && N_g_estrada <= V_TUNEL - V_ESTR && N_g_tunel <= V_ROT - V_TUNEL && V_ROT + N_g_rot <= PL_A / 32, "desenho maior que o lugar dele");
#define FB_L 12          // 96x80 pontos: 3840 bytes
#define FB_A 10
#define FB_Y (FB_A * 8)
#define PRI 0x8000
#define PAL(n) ((n) << 13)

static u32 fb[FB_L * FB_A * 8];
static u16 mapa[64 * 24], mapb[64 * 24], hud[4][40], spr[80][4], hsc[224][2], pal[64], fundo[28];
static u16 nspr;
typedef struct { const void *de; u16 para, palavras; } Dma;
static Dma fila[16]; static volatile u16 nfila, pronto; static volatile u16 quadros, quadro_dma, som_l, dma_l;
static u16 perdidos; static volatile u16 raster;

static u16 linha(void) {            // linha do video, 0..261
    u16 v = VDP_HV >> 8; if (!(VDP_C & 8)) return v; return v <= 0xEA ? v : v + 6;
}
static inline u16 passou(u16 a, u16 b) { return b >= a ? b - a : b + 262 - a; }
static void dma_ja(const void *de, u16 para, u16 n, u32 tipo) {
    u16 ate = (u16)(0u - ((u16)((u32)de >> 1)));     // o DMA nao passa de um limite de 128 KB: parte em dois
    if (ate && ate < n) { dma_ja(de, para, ate, tipo); de = (const u16*)de + ate; para += ate << 1; n -= ate; }
    volatile u16 fim[2]; u32 f = (u32)de >> 1, c = tipo | ((u32)(para & 0x3FFF) << 16) | (para >> 14);
    VDP_C = 0x9300 | (n & 255); VDP_C = 0x9400 | (n >> 8);
    VDP_C = 0x9500 | (f & 255); VDP_C = 0x9600 | ((f >> 8) & 255); VDP_C = 0x9700 | ((f >> 16) & 127);
    fim[0] = c >> 16; fim[1] = c; VDP_C = fim[0]; VDP_C = fim[1];
    quadro_dma += n;
}
static void envia(const void *de, u16 para, u16 palavras) { Dma *d = &fila[nfila++]; d->de = de; d->para = para; d->palavras = palavras; }

void quadro_vint(void) {
    u16 a = linha(), b, i; quadro_dma = 0;
    if (pronto) {
        for (i = 0; i < nfila; i++) dma_ja(fila[i].de, fila[i].para, fila[i].palavras, 0x40000080);
        dma_ja(pal, 0, 64, 0xC0000080);
        nfila = 0; pronto = 0;
    }
    VDP_C = 0x8004 | raster; hint_ptr = fundo + 1; VDP_L = 0xC0000000; VDP_D = fundo[0];
    b = linha(); dma_l = passou(a, b); if (b < 224) hint_ptr += b >> 3;     // o DMA passou do intervalo: acerta o degrade
    asm volatile("move.w #0x2300,%%sr" ::: "cc");       // a partir daqui a interrupcao de linha pode entrar
    msdk_som();
    som_l = passou(b, linha()); quadros++;
}

// ---- texto
static u16 cel(char c) { if (c >= 'a' && c <= 'z') c -= 32; return V_LETRA + (c - 32); }
static void texto(u16 *m, const char *s) { while (*s) *m++ = cel(*s++) | PRI; }
static void centro(u16 y, const char *s) { u16 n = 0, x; for (x = 0; x < 40; x++) mapa[y * 64 + x] = 0; while (s[n]) n++; texto(mapa + y * 64 + 20 - (n >> 1), s); }
static void num(u16 *m, u16 v, u16 casas) { m += casas; do { u16 q = (u32)v / (u16)10; *--m = cel('0' + v - q * 10) | PRI; v = q; casas--; } while (casas && v); while (casas--) *--m = PRI; }

// ---- 3D: solido convexo, faces cheias
static s16 ex[2][FB_Y + 1];
extern void aresta(s16 *e, s32 x, s32 passo, s16 linhas), pinta(u32 *l, const s16 *esq, const s16 *dir, s16 linhas, u32 cor);
static __attribute__((noinline)) void face(const s16 (*p)[2], const u16 *f, u16 n, u16 cor) {
    s16 y0 = 999, y1 = -1; u16 i; u32 c = cor; c |= c << 4; c |= c << 8; c |= c << 16;
    const s16 *a, *b = p[f[0]];
    for (i = n; i--;) {
        s16 dy, *e; a = p[f[i]];
        if (a[1] < y0) y0 = a[1];
        if (a[1] > y1) y1 = a[1];
        dy = b[1] - a[1];
        if (dy > 0) { e = ex[0] + a[1]; aresta(e, ((s32)a[0] << 16) + 0x8000, (s32)divi((s32)(b[0] - a[0]) << 8, dy) << 8, dy); }
        else if (dy < 0) { dy = -dy; e = ex[1] + b[1]; aresta(e, ((s32)b[0] << 16) + 0x8000, (s32)divi((s32)(a[0] - b[0]) << 8, dy) << 8, dy); }
        b = a;
    }
    pinta(fb + y0, ex[0] + y0, ex[1] + y0, y1 - y0, c);
}
static s16 p3[24][2], m[9]; static const u16 *f3; static u16 n3;
static __attribute__((noinline)) void vertices(const u16 *o, u16 ax, u16 ay, u16 az, s16 tam) {
    s16 (*p)[2] = p3; u16 nv = *o++, nf = *o++, i;
    s16 sx = SEN(ax), cx = COS(ax), sy = SEN(ay), cy = COS(ay), sz = SEN(az), cz = COS(az), a = q14(mul(sx, sy)), b = q14(mul(cx, sy));
    m[0] = q14(mul(cy, cz)); m[1] = q14(mul(a, cz)) - q14(mul(cx, sz)); m[2] = q14(mul(b, cz)) + q14(mul(sx, sz));
    m[3] = q14(mul(cy, sz)); m[4] = q14(mul(a, sz)) + q14(mul(cx, cz)); m[5] = q14(mul(b, sz)) - q14(mul(sx, cz));
    m[6] = -sy; m[7] = q14(mul(sx, cy)); m[8] = q14(mul(cx, cy));
    for (i = 0; i < nv; i++, o += 3) {
        s16 x = o[0], y = o[1], z = o[2];
        s16 X = q14(mul(m[0], x) + mul(m[1], y) + mul(m[2], z)), Y = q14(mul(m[3], x) + mul(m[4], y) + mul(m[5], z)), Z = q14(mul(m[6], x) + mul(m[7], y) + mul(m[8], z)) + 420;
        s16 u = FB_L * 4 + divi(mul(X, tam), Z), v = FB_A * 4 + divi(mul(Y, tam), Z);
        p[i][0] = u < 0 ? 0 : u > FB_L * 8 - 1 ? FB_L * 8 - 1 : u; p[i][1] = v < 0 ? 0 : v > FB_Y - 1 ? FB_Y - 1 : v;
    }
    f3 = o; n3 = nf;
}
static __attribute__((noinline)) void faces(u16 quantas) {
    s16 (*p)[2] = p3; const u16 *o = f3; u16 i; if (quantas > n3) quantas = n3; n3 -= quantas;
    for (i = 0; i < quantas; i++) {
        s16 nx = o[0], ny = o[1], nz = o[2]; u16 n = o[3]; const u16 *f = o + 4; o = f + n;
        const s16 *A = p[f[0]], *B = p[f[1]], *C = p[f[2]];
        if (mul(B[0] - A[0], C[1] - A[1]) - mul(B[1] - A[1], C[0] - A[0]) >= 0) continue;
        {   // luz vem de cima, da esquerda e da frente
            s16 X = q14(mul(m[0], nx) + mul(m[1], ny) + mul(m[2], nz)), Y = q14(mul(m[3], nx) + mul(m[4], ny) + mul(m[5], nz)), Z = q14(mul(m[6], nx) + mul(m[7], ny) + mul(m[8], nz));
            s16 l = -(X >> 2) - (Y >> 1) - Z + (Z >> 2) + 20; u16 c = l < 0 ? 1 : l > 83 ? 15 : 1 + (u16)((u32)(u16)l / (u16)6);
            face((const s16(*)[2])p, f, n, c);
        }
    }
    f3 = o;
}

// ---- cenas
static u16 fase3, feitos, t, novo, cena, bate, nivel[13], anel[4], sub, sorte, linha_v; static s16 estx[64]; static u8 esty[64];
static void cores(u16 p, const u16 *c) { u16 i; for (i = 0; i < 16; i++) pal[p * 16 + i] = c[i]; }
static void limpa_mapas(void) { u16 i; for (i = 0; i < 64 * 24; i++) mapa[i] = mapb[i] = 0; }
static void poe(u16 *m, const u16 *o, u16 cols, u16 lins, u16 x, u16 y, u16 base) { u16 i, j; for (j = 0; j < lins; j++) for (i = 0; i < cols; i++) m[(y + j) * 64 + x + i] = *o++ + base; }
static void sprite(s16 x, s16 y, u16 tam, u16 tile) { u16 *s; if (nspr >= 80 || x < -31 || x > 319 || y < -31 || y > 191) return; s = spr[nspr++]; s[0] = y + 128; s[1] = tam << 8 | nspr; s[2] = tile; s[3] = x + 128; }
static void manda_mapas(void) { envia(mapb, PL_B, 64 * 24); envia(mapa, PL_A, 64 * 24); }
static u16 clareia(u16 c, u16 n) { u16 r = (c >> 1 & 7) + n, g = (c >> 5 & 7) + n, b = (c >> 9 & 7) + n; if (r > 7) r = 7; if (g > 7) g = 7; if (b > 7) b = 7; return b << 9 | g << 5 | r << 1; }
static void ceu(const u16 *g, u16 forca) { u16 i; for (i = 0; i < 24; i++) fundo[i] = forca ? clareia(g[i], forca) : g[i]; for (; i < 28; i++) fundo[i] = 0; }

static void estrelas(void) {
    u16 i, *s = spr[nspr]; const u8 *y = esty; s16 *x = estx;     // direto na tabela de sprites
    for (i = 0; i < 48; i++) { u16 v = i & 3; if (v == 3) v = 0; *x -= v + 1; if (*x < 0) *x += 320; *s++ = *y++ + 128; *s++ = ++nspr; *s++ = V_EST + v; *s++ = *x++ + 128; }
}
static void entra(u16 c) {
    u16 i; cena = c; raster = c == 3 || c == 4 ? 0 : 16; limpa_mapas(); for (i = 0; i < 224; i++) hsc[i][0] = hsc[i][1] = 0;
    if (c == 0 || c == 5) { poe(mapa, c ? m_logo2 : m_logo1, 40, 9, 0, 6, V_LOGO | PAL(3) | PRI); cores(3, p_logo); }
    if (c == 0) { centro(18, "MEGA DRIVE - 8 SAMPLES AT ONCE + 5 FM"); centro(20, "LUCNIEMANN  +  BOLLUX78"); centro(22, "< > CHANNEL  A MUTE  B SOLO  C ALL ON"); }
    if (c == 5) { centro(18, "8 SAMPLES + 5 FM + A WHOLE GAME LEFT"); centro(20, "GITHUB.COM/MEGASAMPLEDK"); centro(22, "< > CHANNEL  A MUTE  B SOLO  C ALL ON"); }
    if (c == 1) {
        poe(mapb, m_estrada, 40, 24, 0, 0, V_ESTR | PAL(1)); cores(1, p_estrada);
        for (i = 13; i < 24; i++) { u16 k; for (k = 40; k < 52; k++) mapb[i * 64 + k] = mapb[i * 64 + 39]; for (; k < 64; k++) mapb[i * 64 + k] = mapb[i * 64]; }
        centro(1, "THE 68000 ADDS 4 SAMPLES PER INSTRUCTION");
    }
    if (c == 2) { cores(3, p_logo); cores(2, p_neon); poe(mapa, m_logo2, 40, 9, 0, 1, V_LOGO | PAL(3)); }
    if (c == 3 || c == 4) {
        u16 x, y; poe(mapb, m_tunel, 40, 24, 0, 0, V_TUNEL | PAL(1)); cores(2, c == 3 ? p_obj1 : p_obj2); cores(3, p_bola); pal[17] = 0;
        for (x = 0; x < FB_L; x++) for (y = 0; y < FB_A; y++) mapa[(7 + y) * 64 + 14 + x] = (V_FB + x * FB_A + y) | PAL(2);
    }
    manda_mapas();
}
static const char MSG[] = "       NO PREMIXED MUSIC: 8 REAL SAMPLE VOICES AT 13.3 KHZ ... 60 FPS WITH 3D, DMA, SPRITES AND RASTERS ... THE Z80 NEVER READS THE ROM ... MUSIC: MEGA BLAST ... USE THE PAD TO HEAR EACH CHANNEL ALONE ... CODE IS MIT, USE IT IN YOUR GAME ...       ";
static void letreiro(void) {
    u16 i, p = sub >> 4; s16 x = -(s16)(sub & 15);
    for (i = 0; i < 21; i++, x += 16) { char c = MSG[p + i]; if (!c) { sub = 0; break; } if (c >= 'a' && c <= 'z') c -= 32; if (c != 32) sprite(x, 128 + (SEN((x << 1) + (t << 3)) >> 9), 5, (V_GRANDE + ((c - 32) << 2)) | PAL(2) | PRI); }
    sub += 2;
}
static __attribute__((noinline)) void bolas(void) {
    u16 i, a = t << 2, q = a + t, *s = spr[nspr];
    for (i = 0; i < 40; i++, a += 26, q += 77) {
        *s++ = 128 + 88 + (COS(a + (a >> 1)) >> 8) + (SEN(q) >> 10); *s++ = 5 << 8 | ++nspr;
        *s++ = V_BOLA | PAL(3) | PRI; *s++ = 128 + 152 + (SEN(a) >> 7) + (SEN(a + a + a) >> 10);
    }
}
static void desenha(void) {
    u16 i; s16 g = LINHA; u16 pad = g < 0 ? 0 : (u16)g >> 6, c = pad < 4 ? 0 : pad < 8 ? 1 : pad < 10 ? 2 : pad < 14 ? 3 : pad < 16 ? 2 : pad < 20 ? 4 : 5;
    novo = 0; if (c != cena) { entra(c); novo = 1; }
    if (c == 0) {
        s16 am = g < 48 ? (48 - g) << 1 : bate; ceu(d_noite, 0); estrelas();
        for (i = 40; i < 128; i++) hsc[i][0] = mul(SEN((i << 4) + (t << 4)) >> 8, am) >> 6;
    } else if (c == 1) {
        s16 curva = SEN(t << 1) >> 8; u16 f = t >> 1; ceu(d_por, bate >> 3);
        for (i = 0; i < 8; i++) { u16 k = (i + f) & 7; pal[16 + 7 + i] = k < 4 ? 0x0402 : 0x0804; }
        pal[31] = clareia(0x0C2E, bate >> 1);
        for (i = 104; i < 192; i++) { u16 d = i - 104; hsc[i][1] = mul(curva, (d * d) >> 6) >> 6; }
    } else if (c == 2) {
        ceu(d_noite, bate >> 3); estrelas(); letreiro();
        for (i = 8; i < 80; i++) hsc[i][0] = SEN((i << 3) + (t << 3)) >> 11;
    } else if (c == 3 || c == 4) {
        const u16 *k = c == 3 ? (pad & 1 ? c_tunel3 : c_tunel1) : (pad & 1 ? c_tunel1 : c_tunel2); u16 f = 13 - (u16)((u32)t % 14);
        { u16 *q = pal + 18; k += f; if (bate > 12) for (i = 14; i; i--) *q++ = clareia(*k++, 2); else for (i = 14; i; i--) *q++ = *k++; }
        fundo[0] = 0;
        if (c == 4) bolas();
        else for (i = 0; i < 12; i++) { u16 a = (t << 2) + i * 85; sprite(152 + (SEN(a) >> 7), 88 + (COS(a) >> 8), 5, V_BOLA | PAL(3) | (COS(a) > 0 ? PRI : 0)); }
    } else { ceu(d_noite, 0); estrelas(); for (i = 40; i < 128; i++) hsc[i][0] = SEN((i << 2) + (t << 3)) >> 10; }
}
// o objeto 3D usa so o tempo que sobra em cada quadro: quando acaba, vai para a tela (20 a 30 vezes por segundo). O resto anda a 60
static void sobra3d(void) {
    if (cena != 3 && cena != 4) { fase3 = 0; return; }
    if (novo) return;
    if (!fase3) { if (linha() > 105) return; limpa_fb(fb); vertices(cena == 3 ? o_cubocta : o_dodeca, t << 2, t * 5, t * 3, 146 + bate); fase3 = 1; }
    while (n3) { if (linha() > 158) return; faces(1); }
    envia(fb, V_FB << 5, sizeof fb >> 1); fase3 = 0; feitos++;
}
static __attribute__((noinline)) void medidores(u16 ev) {
    u16 i, n, *h = hud[1] + 1, *v = nivel;
    for (i = 0; i < 13; i++, ev >>= 1, v++, h += 3) {
        n = *v; if (ev & 1) n = 32; else if (n) n--; else continue;
        *v = n; n >>= 1;
        if (n > 8) { h[0] = h[1] = (V_MED + 8) | PRI; h[-40] = h[-39] = (V_MED - 8 + n) | PRI; }
        else { h[0] = h[1] = (V_MED + n) | PRI; h[-40] = h[-39] = V_MED | PRI; }
    }
}
// ---- controle: setas escolhem o canal, A cala, B deixa so ele, C liga todos
static u16 escolhido, ajuda, antes, mexeu;
static const char ESTADO[] = "SOUND  0% VIDEO   0% DMA  . KB LOST   0 ", AJUDA[] = "< > CHANNEL  A MUTE  B SOLO  C ALL ON   ";
static u16 le_pad(void) {       // bit 2 esquerda, 3 direita, 4 B, 5 C, 6 A
    u16 b; PAD = 0x40; asm volatile("nop\n\tnop\n\tnop"); b = ~PAD & 0x3C; PAD = 0; asm volatile("nop\n\tnop\n\tnop"); if (!(PAD & 0x10)) b |= 0x40; PAD = 0x40; return b;
}
static void rotulos(void) {
    static const char L[] = "SSSSSSSSFFFFF", N[] = "1234567812345"; u16 i, m = MUDO, *h = hud[2] + 1;
    for (i = 0; i < 13; i++, m >>= 1, h += 3) {
        u16 e = m & 1; if (ajuda && i == escolhido) e += 2;
        if (!e) { h[0] = cel(L[i]) | PRI; h[1] = cel(N[i]) | PRI; }
        else { u16 g = V_ROT + (e - 1) * 10; h[0] = (g + (i < 8 ? 0 : 1)) | PRI; h[1] = (g + 1 + N[i] - '0') | PRI; }
    }
}
static void controle(void) {
    u16 b = le_pad(), n = b & ~antes, bit = 1 << escolhido, so = MUDO == (TODOS ^ bit); antes = b; mexeu = 0;
    if (n) {
        if (n & 0x0C && ajuda) {        // (a primeira seta so mostra onde esta)
            if (n & 8) escolhido = escolhido == 12 ? 0 : escolhido + 1; else escolhido = escolhido ? escolhido - 1 : 12;
            if (so) MUDO = TODOS ^ (1 << escolhido);        // ouvindo um canal sozinho: a seta passa para o vizinho
        }
        if (n & 0x40) MUDO ^= bit;
        if (n & 0x10) MUDO = so ? 0 : TODOS ^ bit;
        if (n & 0x20) MUDO = 0;
        if (!ajuda) texto(hud[3], AJUDA);
        ajuda = 480; mexeu = 1; rotulos();
    } else if (ajuda && !--ajuda) { texto(hud[3], ESTADO); mexeu = 1; rotulos(); }
}
// desenhos da partida: vem compactados (LZSS, ver graficos.py) e passam por um pedaco da RAM que o jogo nao usa
#define RASCUNHO ((u8*)0xFFFF9000)
static __attribute__((noinline)) const u16 *abre(const volatile u8 *z, u16 total) {   // volatile: senao o gcc junta dois bytes num .w em endereco impar, e o 68000 para
    u8 *o = RASCUNHO, *fim = o + total; u16 s = 0;
    while (o < fim) {
        if (!(s >>= 1) || !(s & 0xFF00)) s = 0xFF00 | *z++;
        if (s & 1) { u16 v = *z++ << 8; v |= *z++; { const u8 *c = o - 1 - (v >> 4); u16 l = (v & 15) + 3; while (l--) *o++ = *c++; } }
        else *o++ = *z++;
    }
    return (const u16*)RASCUNHO;
}
int main(void) {
    static const u16 reg[] = {0x8004, 0x8134, 0x8230, 0x8334, 0x8407, 0x8578, 0x8600, 0x8700, 0x8800, 0x8900, 0x8A07, 0x8B03, 0x8C81, 0x8D3D, 0x8E00, 0x8F02, 0x9001, 0x9100, 0x9298};
    static const struct { const u16 *d; u16 v, n; } sobe[] = {{g_rot, V_ROT, N_g_rot}, {g_letra, V_LETRA, N_g_letra}, {g_med, V_MED, N_g_med}, {g_estrela, V_EST, N_g_estrela}, {g_bola, V_BOLA, N_g_bola},
        {g_grande, V_GRANDE, N_g_grande}, {g_logo1, V_LOGO, N_g_logo1}, {g_estrada, V_ESTR, N_g_estrada}, {g_tunel, V_TUNEL, N_g_tunel}};
    u16 i, k, ini, msom = 0, mvid = 0, mdma = 0, ult, logo = 0; u32 j;
    cena = 99; sorte = 0x1234;       // (nada de valor inicial nas variaveis: .data vai para a ROM)
    for (i = 0; i < sizeof reg / 2; i++) VDP_C = reg[i];
    VDP_L = 0x40000000; for (j = 0; j < 32768; j++) VDP_D = 0;
    for (i = 0; i < 9; i++) { const u16 *d = sobe[i].d; if (d != g_logo1) d = abre((const volatile u8*)d, sobe[i].n << 5); u32 a = (u32)sobe[i].v << 5; VDP_L = 0x40000000 | (a & 0x3FFF) << 16 | a >> 14; for (j = (u32)sobe[i].n << 4; j; j--) VDP_D = *d++; }
    VDP_L = 0x40000010; VDP_D = 0; VDP_D = 0;
    for (i = 0; i < 64; i++) { sorte = sorte * 25173 + 13849; estx[i] = (sorte >> 7) % 320; sorte = sorte * 25173 + 13849; esty[i] = (sorte >> 8) % 184; }
    pal[1] = 0x0200; pal[4] = 0x0622; pal[7] = 0x0A44; pal[9] = 0x0C88; pal[13] = 0x00A2; pal[14] = 0x04E6; pal[15] = 0x0EEE;
    texto(hud[2], " S1 S2 S3 S4 S5 S6 S7 S8 F1 F2 F3 F4 F5 "); texto(hud[3], ESTADO); PAD = 0x40; *(volatile u8*)0xA10009 = 0x40;
    for (i = 0; i < 13; i++) nivel[i] = 1;
    msdk_comeca(); msdk_som(); msdk_som(); msdk_som(); EVENTO = 0;
    VDP_C = 0x8014; VDP_C = 0x8174; asm volatile("move.w #0x2300,%%sr" ::: "cc");
    ult = quadros;
    for (;;) {
        u16 ev; ini = linha(); k = quadros;
        nspr = 0; controle(); ev = EVENTO & ~MUDO; EVENTO = 0;
        { u16 e = anel[t & 3]; medidores(e); if (e & 1) bate = 16; else if (bate) bate--; } anel[t & 3] = ev;       // o som sai uns 4 quadros depois de montado
        desenha();
        // o segundo logotipo entra no lugar do primeiro aos poucos, enquanto a estrada passa (e volta no fim)
        if (cena == 1 && logo < N_g_logo2) { u16 n = N_g_logo2 - logo; if (n > 32) n = 32; envia(g_logo2 + (logo << 4), (V_LOGO + logo) << 5, n << 4); logo += n; }
        if (cena == 0 && logo && !novo) { envia(g_logo1, V_LOGO << 5, N_g_logo1 << 4); logo = 0; }
        if (nspr) spr[nspr - 1][1] &= 0xFF00; else { spr[0][0] = spr[0][1] = spr[0][2] = spr[0][3] = 0; }
        envia(spr, SPR, nspr ? nspr << 2 : 4);
        if (cena < 3 || cena == 5) envia(hsc, HSC, 448); else if (t & 1) envia(hsc, HSC, 192);
        envia(hud[0], PL_W + 24 * 128, 40); envia(hud[1], PL_W + 25 * 128, 40);
        if (mexeu || (t & 15) == 0) { envia(hud[2], PL_W + 26 * 128, 40); envia(hud[3], PL_W + 27 * 128, 40); }
        if ((t & 15) == 0) {
            if (!ajuda) {
            // medias de 16 quadros -> porcento do quadro (262 linhas)
            num(hud[3] + 6, (u16)((u32)mul(msom, 25) / (u16)1048), 2); { u16 v = (u32)mul(mvid, 25) / (u16)1048; num(hud[3] + 16, v > 999 ? 999 : v, 3); }
            { u16 d = (u32)mul(mdma >> 4, 20) / (u16)1024; u16 q = d / (u16)10; num(hud[3] + 25, q, 1); num(hud[3] + 27, d - q * 10, 1); }
            num(hud[3] + 36, perdidos > 9999 ? 9999 : perdidos, 4); }
            msom = mvid = mdma = 0;
        }
        sobra3d();
        linha_v = passou(ini, linha()); if (quadros != k) linha_v = 262;
        msom += som_l; mvid += linha_v + dma_l;
        pronto = 1; while (pronto) ;
        mdma += quadro_dma;
        if ((u16)(quadros - ult) > 1) perdidos += quadros - ult - 1;
        ult = quadros; t++;
    }
}
