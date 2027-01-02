# MegaSampleDK

**English** | [Português](#português)

A compiler + driver that plays **8 samples at the same time** on the Mega Drive / Genesis and still leaves the console free for the game.

![Mega Blast, the MegaSampleDK demo for the Sega Mega Drive / Genesis](docs/imagens/demo.gif)

**[Play it in your browser](https://megasampledk.github.io/MegaSampleDK/)** | **[Download the demo ROM](https://github.com/MegaSampleDK/MegaSampleDK/raw/main/docs/MegaBlast.bin)** | [The same in high quality](https://github.com/MegaSampleDK/MegaSampleDK/raw/main/docs/MegaBlast-alta.bin) | [Samples-only ROM](https://github.com/MegaSampleDK/MegaSampleDK/raw/main/docs/MegaSampleDK-prova.bin) | [Video with sound](https://github.com/MegaSampleDK/MegaSampleDK/raw/main/docs/MegaBlast.mp4)

The song: [open it in Chiptune Studio](https://lucniemann.github.io/registro-gamer/chiptune-player/tracker.html?abrir=https://megasampledk.github.io/MegaSampleDK/MegaBlast.fur) | [VGM](https://github.com/MegaSampleDK/MegaSampleDK/raw/main/docs/MegaBlast.vgm) | [VGZ](https://github.com/MegaSampleDK/MegaSampleDK/raw/main/docs/MegaBlast.vgz) | [.fur project](https://github.com/MegaSampleDK/MegaSampleDK/raw/main/docs/MegaBlast.fur) (**only works in our [Chiptune Studio](https://lucniemann.github.io/chiptune-studio/)**, not in the regular Furnace) | [.msdk](https://github.com/MegaSampleDK/MegaSampleDK/raw/main/docs/MegaBlast.msdk) (our song format: keeps the sample channels apart in the Chiptune Player; [description](https://github.com/LucNiemann/furnace/blob/registro-gamer/doc/7-systems/msdk.md))

This is an early proof of concept. It has been tested in three emulators, **not yet on a real console**: if you have a flashcart, please
try it and [tell us](https://github.com/MegaSampleDK/MegaSampleDK/issues) how it went (console model, a photo of the bottom line and, if possible, a recording).

This repository starts with a **working proof**: a ROM that plays the 8 sample voices of the song *Mega Blast* (2:15) using about
**10% of the 68000**. What is missing is turning it into a game driver (FM, PSG, sound effects). The path is at the end of this section.

## Where to put each sample: PSG or DAC

**Samples on the PSG sound better than on the DAC. Use the three PSG square channels for melodies, and the DAC for drums and percussion.**

On the DAC, all sample channels share the same 8 bits and the same rate, so each one gets quieter and duller as you add more. On the PSG, each
channel has its own output and its own rate. The Chiptune Studio system and the song files (.fur, .vgm, .msdk) use **5 channels on the DAC and 3 on
the PSG**. The PSG noise channel is not used: on a real console it stays silent when it is fed samples.

The ROMs on this page are older: they still play all 8 voices on the DAC. The same ROM with only the 5 DAC voices of the new layout, measured
in Genesis Plus GX (the 3 PSG voices are not in this ROM yet, so their cost is not counted):

| *Mega Blast*, normal quality | 8 voices on the DAC | 5 voices on the DAC |
|---|---|---|
| 68000 used by sound, average | 9.9% | **7.7%** |
| Level of each sample | 0 dB | **+3.4 dB** |
| Signal above the noise (rounding only) | 28.0 dB | **32.2 dB** |

In the song files the DAC runs at 26.6 kHz instead of 13.3 kHz, which brings back the treble. This rate is **not tested on the console yet**: it gives
the driver half the time per sample. The PSG is also about 3 dB louder than it would be on the console, compared with the FM and the DAC.

## Can I use it in my game today?

Everything is here and free to use (MIT), but **it is not a ready-made game driver yet**.

| | |
|---|---|
| Building the ROMs, reading and changing the code | works |
| 8 sample voices + 5 FM channels with video running | works in the demo (`demo/`) |
| Muting any channel | works in the demo |
| Two sound qualities: normal (~10% of the 68000) and high (~16%) | works, tested in emulators |
| ROMs larger than 4 MB, with bank switching | works, tested in emulators up to 16 MB |
| Your own samples and notes | works, but the song has to be written as text (`musica.txt`) |
| Your own FM music | not yet: the FM file of the demo was made for this song, and there is no converter here |
| Importing from Furnace, VGM or XGM | not yet |
| Game sound effects over the music | not yet |
| SGDK library | not yet |
| PAL (50 Hz) and real console | not tested |

If you write 68000 assembly, `demo/inicio.s` is the place to start. For everyone else, it is better to wait for the SGDK library.

## The idea in one sentence

The compiler gets every sound ready in advance (rate, pitch and volume), in a form that lets the 68000 **add 4 samples with a single
instruction**. The Z80 does what it is good at: feeding the DAC on time, without ever reading the ROM.

## Why current drivers stop at 3 voices

The YM2612 has only one DAC, so playing several samples means someone has to add them up. In XGM2 and MDSDRV the Z80 does the adding,
and both go up to 3 voices at ~13.3 kHz. At that rate the Z80 has ~269 cycles per sample, and much of that goes into reading the ROM,
saturating and writing to the DAC.

## How it works

### 1. The compiler does everything that can be done in advance

Each combination of *(sample, note, volume, voice)* used by the song becomes a ready-made **variant**:

- at the final rate (13,317 Hz), already at the right pitch and volume;
- in **unsigned** 8-bit, with a fixed offset per voice;
- trimmed to the longest time it is ever heard, in blocks of 224 samples.

The console does no volume, pitch or saturation math. Vibrato, slides and filters are also baked into the variant.

### 2. The packed sum

A 32-bit register holds 4 samples. `add.l (a1)+,d0` adds all 4 at once, in 14 cycles:

```
move.l (a0)+,d0     | voice 1: 4 samples
add.l  (a1)+,d0     | voice 2
add.l  (a2)+,d0     | voice 3
add.l  (a3)+,d0     | voice 4
move.l d0,(buf).w
```

This only works if no byte ever goes above 255, otherwise the carry corrupts the neighbouring sample. The compiler guarantees it: it
plays the whole song internally, finds the highest possible overall volume and picks each voice's offset so that the sum is **always
between 0 and 255**. That is why samples must be unsigned: negative numbers would generate carries.

Only the voices that are playing are added. An idle or muted voice is always the same number, so all of them go in as one constant. Up to 4 voices
take one pass; 5 to 8 take two, because there are not enough address registers for 8 sources and a destination.

### 3. Handing it to the Z80

The 68000 builds the block in its own RAM and copies it to Z80 RAM with `movep.l`, which writes 4 bytes to every other address. Blocks
are interleaved in pairs: one on even addresses, the other on odd ones.

The Z80 is stopped for only 8 samples at a time, for about a seventh of a sample. The pace comes from the YM2612 **Timer A**
(53,267 / 4 = 13,317 Hz), so a short stop makes one sample jitter and does not delay the music. The DAC register is always left
selected, so the sample goes out as soon as the timer fires.

Jitter matters: a sample that comes out late is also noise. In the first version it made more noise than the rounding did.

**A nice consequence:** the Z80 never reads the ROM. The classic problem of it fighting video DMA for the bus goes away.

### 4. Timing

One block = 224 samples = 16.8 ms, slightly longer than an NTSC frame. One call per frame keeps 4 blocks in reserve.
Sound comes out with ~50 to 65 ms of latency.

## What was measured

Test song: 135.6 s, 8 voices, 55 samples, 7 or 8 voices sounding together 30% of the time.

| | |
|---|---|
| Everything, with FM, in the demo: notes, sum, copy and bus waits | **9.9%** of the frame on average, 15% with most voices playing (high quality: **15.6%** and 22%) |
| The same when all 8 voices were always added | 12.0% on average (older version) |
| DAC bytes identical to the prediction | **1,996,745 of 1,996,745** (high quality: 1,996,828 of 1,996,828) |
| Gaps longer than 2 samples | 2 in 2 million (high quality: none) |
| Sound data in ROM | 881 KB (207 variants) + 10.6 KB of notes (high quality: 1,809 KB) |

Measured in Genesis Plus GX. **It has not been tested on a real console yet.**

## Normal or high quality

```
sh compilar-demo.sh                     # normal
QUALIDADE=alta sh compilar-demo.sh      # high quality
```

In **normal** quality each sound is stored in 8 bits, so the sum carries up to 8 rounding errors. In **high** quality the sounds are stored
in 16 bits and only the sum is rounded to the 8 bits of the DAC, which is the best the DAC can do. The 68000 then adds 2 samples per
instruction instead of 4. The DAC, the rate (13.3 kHz) and the Z80 program are the same.

| *Mega Blast*, whole song with FM and video | First version | Normal | High |
|---|---|---|---|
| 68000 used by sound, average | 9.8% | **9.9%** | **15.6%** |
| 68000 used by sound, with most voices playing | 14.5% | 15% | 22% |
| Sound data in ROM | 903 KB | 903 KB | 1,810 KB |
| Signal above the noise: rounding only | 28.0 dB | 28.0 dB | 34.8 dB |
| Signal above the noise: rounding + jitter | 24.5 dB | **26.9 dB** | **31.0 dB** |

Use normal in a heavy game, high in openings, menus, demos and light games. The choice is made when building: the driver reads it from the
`.inc` file the compiler writes. High quality needs a 448-byte buffer in RAM instead of 224.

The noise was calculated from the log of Genesis Plus GX: the value and the exact time of every byte on the DAC, compared with the ideal sum.
It is not a recording. A real console can have a different jitter.


## The alternatives, compared on the same song

| Approach | ROM | 68000 | When to use it |
|---|---|---|---|
| **Packed sum (this one)** | 881 KB (high: 1,809 KB); grows with the *sounds* | ~10% (high: ~16%) | long songs, or several songs sharing sounds |
| Premix everything, 8-bit | 1,746 KB; grows with *time* (13 KB/s) | ~0% | jingles, intros |
| Premix everything, 4-bit (ADPCM) | ~873 KB (6.5 KB/s) | ~0% | short looping songs; XGM2 can already play this today |
| Add all 8 on the Z80 | smaller | ~0% | does not fit at 13 kHz |

Premixing and **reusing repeated chunks** was the first idea, and it did not work for this song: out of 336 chunks of 0.4 s, 324 were
different. If a single voice changes, the whole chunk is a new one. It may pay off in much more repetitive songs.

## Running it

```
sh compilar.sh      # creates saida/megasampledk.bin (QUALIDADE=alta in front: high quality)
```

It needs Python 3 (numpy, scipy), `z80asm` and `binutils-m68k-linux-gnu`. The green bar at the top of the screen is the 68000 time
spent on sound.

| File | What it is |
|---|---|
| `ferramentas/compilador.py` | the compiler: song + samples → `dados.bin` |
| `driver/rom.s` | test ROM; the driver part is the `som` routine |
| `driver/soma.s` | the mixing itself, shared by the test ROM and the demo |
| `driver/z80.asm` | Z80 program |
| `exemplo/` | the example song (only its 8 sample voices) and its sounds |
| `teste/` | the test: compares every byte that reached the DAC with the prediction |
| `docs/` | the web page with the demo in an emulator, the ready ROMs and the video |

`musica.txt` format: `SMP id file rate ...` (signed 8-bit), `AMI id name sample`, `LEN rows patterns`,
`N channel pattern row note instrument volume` (channels 6 to 13; note 108 = original rate, −1 = stop; volume 0–127 on the first four
and 0–15 on the others).

## The demo: sound and video at the same time

`demo/` is a small demoscene production with the full *Mega Blast*: the 8 sample voices **plus the 5 FM channels**, with a video load
similar to a game. `sh compilar-demo.sh` creates `saida/megablast.bin` (it also needs `gcc-m68k-linux-gnu` and Pillow).

Filled 3D objects, a tunnel, a road with per-line scrolling, up to 66 sprites, colour changes by line interrupt and up to 4.7 KB of DMA
per frame. The bottom line is a live meter: % of the frame used by sound and by video, DMA per frame and lost frames.

| Measured in Genesis Plus GX, over the whole song and its loop | |
|---|---|
| Sound: 8 samples + FM, in the video interrupt | 9.9% of the frame on average, 15% with most voices playing (high quality: 15.6% and 22%) |
| Sound + video in the heaviest scenes | ~71 to 74% of the frame on average (high quality: ~72 to 75%, with the 3D object updating a little less often) |
| Lost frames | 10 in 8,300, in both qualities |
| DAC bytes identical to the prediction | 1,901,673 of 1,901,673 (high: 1,902,043 of 1,902,043) |
| FM writes in the right order and block | 29,408 of 29,408, in both |
| Gaps longer than 2 samples | 63 in 1.9 million, the longest is 2.8 samples (high: 4, the longest is 2.2) |

Checked again in BlastEm, which is stricter about timing: 1,901,968 of 1,901,968 DAC bytes and 29,408 of 29,408 FM writes identical in
the demo (high quality: 1,902,251 of 1,902,251 and 29,408 of 29,408), and the proof ROM is also 100% identical in both qualities. The balance between FM and samples is within 0 to 1.1 dB of the original
Furnace project (60 Hz to 2.5 kHz). Above ~5 kHz the samples are duller than in the project, because of the 13.3 kHz rate.

The screen runs at 60 frames per second. The 3D object uses only the time left in each frame, so it updates 20 to 25 times per second.
FM goes to the Z80 together with each sound block, at most one write per sample, so samples and FM never drift apart.

### ROM size

The whole demo fits in **1 MB** (8 megabits). None of the savings below changes a single byte of sound or a single pixel.

| | Before | Now |
|---|---|---|
| Samples | 946 KB | **903 KB**: a block equal to another one, or to silence, is stored once (each sound is a chain of pieces) |
| FM | 101 KB | **37 KB**: repeated parts of the song are stored once; the 68000 only changes a pointer, nothing is unpacked while playing |
| Graphics loaded at start-up | 35 KB | **11 KB**: LZSS, unpacked before the demo starts |
| Notes | 11 KB | 11 KB |

The trade is ROM for CPU: one second of ready-made sound costs 13 KB, and each extra note or volume of a sample is another copy. *Mega Blast*
is a showcase with 208 ready-made sounds. In a game, songs should share the same sounds.

### ROMs larger than 4 MB

The driver supports the standard SEGA mapper (the one in Super Street Fighter 2, header `SEGA SSF`), up to 32 MB. It turns itself on when the
sounds go past 4 MB; force it with `BANCOS=1`.

- Each of the 4 voices added in a pass reads through its own 512 KB window (`200000`, `280000`, `300000`, `380000`), so voices can be in 4 different
  banks at once. Between the two passes the driver writes 4 registers. No sound is copied to RAM.
- The compiler never leaves a block across two banks. The notes, the table and the FM must stay in the first 2 MB.
- The game can use those windows too, outside `msdk_som`: write the 4 banks it wants to `msdk_janelas` and the driver restores them when it finishes.
  An interrupt that fires during `msdk_som` must not read through them.
- Measured cost in Genesis Plus GX: 9.9% → 10.4% of the frame (high quality: 15.6% → 16.4%). ROMs up to 4 MB pay nothing.

| *Mega Blast* with its sounds spread over the whole ROM | Bytes on the DAC identical to the prediction |
|---|---|
| 8 MB | 100% in Genesis Plus GX, BlastEm and PicoDrive |
| 16 MB | 100% in BlastEm and PicoDrive |

To repeat it: `ESPALHA=8 sh compilar-demo.sh`. How far it goes on a real console depends on the cartridge or flashcart, and that has not been tested.

### Listen to each channel

Left / right choose a channel, **A** mutes it, **B** plays it alone (then left / right walk through the channels one by one) and **C** turns
everything back on. The choice stays in memory when the song loops.

This works because nothing is premixed: the 8 voices only meet when the 68000 adds them. A muted voice keeps moving, but the 68000 adds its
silence instead, so it comes back at the right point. An FM channel is muted by turning off its left and right outputs. Costs two instructions per voice.
In a game, write the mask to `msdk_mudo` (bits 0-7: samples, 8-12: FM).

Tested in Genesis Plus GX with 20 changes of mask and the loop of the song: 8,767 of 8,767 sound blocks identical to the prediction (high quality: 8,788 of 8,788).

## What is missing to become a game driver

In order. A step is only done when its test passes.

1. **Test on a console.** Run the ROM on a Mega Drive with a flashcart and record the sound.
   *Done when:* it sounds the same as the emulator, with no new noise.
2. **DMA at the same time.** Do 7 KB of DMA per frame. The 68000 is halted during DMA, so `som` must run outside of it.
   *Done when:* the DAC bytes are still identical.
   *Status:* works in the demo with up to 4.7 KB per frame, in the emulator. 7 KB per frame and the console are still to be tested.
3. **FM.** Only the Z80 can write to the YM2612, because it keeps the DAC register selected. The 68000 puts (register, value) pairs in a
   queue in Z80 RAM, during the same stop used to copy the sound. The Z80 uses ~135 of its 269 cycles per sample, which leaves time for
   one write per sample, going back to register 2Ah afterwards.
   *Done when:* 5 FM channels play along and the jitter does not increase.
   *Status:* works in the demo, in the emulator (`demo/z80.asm`, `demo/inicio.s`). Console still to be tested.
4. **PSG.** The 68000 writes directly to `C00011`. In the current ROMs the PSG is **free**: all 8 voices come out of the DAC. Next: 5 voices on the DAC and 3 on the PSG, as in the song files.
5. **Game sound effects.** Reserve one or two voices. The compiler treats each effect as a variant and sets aside its share of the
   0 to 255 range, so any effect can start at any time without overflowing.
   *Done when:* firing every effect at any point never goes above 255.
6. **SGDK library.** `MSDK_init`, `MSDK_play`, `MSDK_stop`, `MSDK_sfx`, `MSDK_frame` (once per frame).
7. **VGM / XGM / Furnace input.** Read the samples from the DAC and PSG streams and build the voices.
8. **Saving ROM.** Choose which voice plays each note to repeat fewer variants; share variants between songs; half rate for bass
   sounds; premix two voices that always play together.
9. **Quality.** What is left is jitter (the Z80 waits for the timer in steps of 21 cycles, and the 68000 still stops it during the sum)
   and the 13.3 kHz rate, which cuts everything above 6.6 kHz.
10. **PAL.** It runs at 50 frames per second: it needs bigger blocks or two calls on some frames.

### Rules that must not be broken

- The sum of the 8 offsets is constant. A stopped voice reads **its own silence** (its offset), never zero.
- Every piece of sound starts at an even address and its size is a multiple of 224 samples. The end of a piece can point to the next one.
- The compiler **fails** if the sum leaves 0..255. Never leave that for the console to solve.
- Stop the Z80 for as short as possible (`PARADA` in `driver/soma.s`): every stop makes the rhythm shake, and that is noise.
- `msdk_som` cannot be entered twice: the frame interrupt may arrive while it is still running (there is a lock for that).
- After changing the driver, run `teste/confere.py`: it must give 100%, in both qualities.

### More voices (calculated, not tested)

Each voice that is playing costs 784 cycles per frame, 0.6% of the 68000. With 16 voices the sum would be close to 15%. The limit becomes the
volume of each voice, because they all share the same 0 to 255 range.

## Test

The test uses Genesis Plus GX (libretro) with `teste/registro-do-dac.patch`, which logs every write to the YM2612, and `teste/roda.c`,
which runs the ROM without a window. Then: `python3 teste/confere.py log-file saida/soma.npy`. The patch and `roda.c` follow the
emulator's license and are only for testing; the driver uses nothing from it.

## Credits

A project by Luciano Niemann ([LucNiemann](https://github.com/LucNiemann), Registro Gamer) and Daniel
([bollux78](https://github.com/bollux78)). Consulted to understand what already exists, with no code copied:
[SGDK / XGM2](https://github.com/Stephane-D/SGDK) by Stephane Dallongeville;
[MDSDRV](https://github.com/superctr/MDSDRV) by superctr;
[Mega PCM 2](https://github.com/vladikcomper/MegaPCM) by Vladikcomper.
The demo's small font is [font8x8](https://github.com/dhepper/font8x8), public domain.

## License

[MIT](LICENSE): free to use in any game, including commercial ones, as long as the copyright notice is kept. The exception is the two
emulator files in `teste/`, as explained under "Test", and the emulator used by the web page, in `docs/emulador/`, which keeps its own
licenses (GPL-3.0 and a non-commercial one).

---

# Português

[English](#megasampledk) | **Português**

Compilador + driver para tocar **8 amostras ao mesmo tempo** no Mega Drive e ainda sobrar console para o jogo.

![Mega Blast, a demo do MegaSampleDK para Mega Drive](docs/imagens/cenas.png)

**[Abrir no navegador](https://megasampledk.github.io/MegaSampleDK/)** | **[Baixar a ROM da demo](https://github.com/MegaSampleDK/MegaSampleDK/raw/main/docs/MegaBlast.bin)** | [A mesma em alta qualidade](https://github.com/MegaSampleDK/MegaSampleDK/raw/main/docs/MegaBlast-alta.bin) | [ROM só com as amostras](https://github.com/MegaSampleDK/MegaSampleDK/raw/main/docs/MegaSampleDK-prova.bin) | [Vídeo com som](https://github.com/MegaSampleDK/MegaSampleDK/raw/main/docs/MegaBlast.mp4)

A música: [abrir no Chiptune Studio](https://lucniemann.github.io/registro-gamer/chiptune-player/tracker.html?abrir=https://megasampledk.github.io/MegaSampleDK/MegaBlast.fur) | [VGM](https://github.com/MegaSampleDK/MegaSampleDK/raw/main/docs/MegaBlast.vgm) | [VGZ](https://github.com/MegaSampleDK/MegaSampleDK/raw/main/docs/MegaBlast.vgz) | [projeto .fur](https://github.com/MegaSampleDK/MegaSampleDK/raw/main/docs/MegaBlast.fur) (**só funciona no nosso [Chiptune Studio](https://lucniemann.github.io/chiptune-studio/)**, não no Furnace normal) | [.msdk](https://github.com/MegaSampleDK/MegaSampleDK/raw/main/docs/MegaBlast.msdk) (nosso formato de música: guarda os canais de amostra separados no Chiptune Player; [descrição](https://github.com/LucNiemann/furnace/blob/registro-gamer/doc/7-systems/msdk.md))

Isto é uma prova de conceito, ainda no começo. Foi testada em três emuladores, **ainda não num console de verdade**: se você tem
flashcart, teste e [conte para nós](https://github.com/MegaSampleDK/MegaSampleDK/issues) como foi (modelo do console, foto da última linha da tela e, se der, uma gravação).

Este repositório começa com uma **prova que funciona**: uma ROM que toca as 8 vozes de amostra da música *Mega Blast*, de 2:15, gastando
cerca de **10% do 68000**. Falta transformar isso em driver de jogo (FM, PSG, efeitos). O caminho está no fim.

## Onde pôr cada amostra: PSG ou DAC

**Amostra no PSG tem qualidade superior à do DAC. Use os três canais de onda quadrada do PSG para melodias, e o DAC para bateria e percussão.**

No DAC, todos os canais de amostra dividem os mesmos 8 bits e a mesma taxa, então cada um fica mais baixo e mais abafado quanto mais canais houver.
No PSG, cada canal tem a própria saída e a própria taxa. O sistema do Chiptune Studio e os arquivos da música (.fur, .vgm, .msdk) usam **5 canais no
DAC e 3 no PSG**. O canal de ruído do PSG não entra: no console ele fica mudo quando recebe amostras.

As ROMs desta página são mais antigas: ainda tocam as 8 vozes no DAC. A mesma ROM só com as 5 vozes de DAC da divisão nova, medida no Genesis
Plus GX (as 3 vozes do PSG ainda não estão nessa ROM, então o custo delas não entra na conta):

| *Mega Blast*, qualidade normal | 8 vozes no DAC | 5 vozes no DAC |
|---|---|---|
| 68000 gasto com o som, média | 9,9% | **7,7%** |
| Nível de cada amostra | 0 dB | **+3,4 dB** |
| Sinal acima do chiado (só arredondamento) | 28,0 dB | **32,2 dB** |

Nos arquivos da música o DAC roda a 26,6 kHz em vez de 13,3, o que devolve os agudos. Essa taxa **ainda não foi testada no console**: sobra metade do
tempo por amostra para o driver. O PSG também está cerca de 3 dB mais alto do que ficaria no console, comparado com o FM e o DAC.

## Já dá para usar no meu jogo?

Está tudo aqui e o uso é livre (MIT), mas **ainda não é um driver de jogo pronto**.

| | |
|---|---|
| Montar as ROMs, ler e mudar o código | funciona |
| 8 vozes de amostra + 5 canais de FM com vídeo rodando | funciona na demo (`demo/`) |
| Calar qualquer canal | funciona na demo |
| Duas qualidades de som: normal (~10% do 68000) e alta (~16%) | funciona, testado em emuladores |
| ROM maior que 4 MB, com troca de bancos | funciona, testado em emuladores até 16 MB |
| Suas amostras e notas | funciona, mas a música tem que ser escrita em texto (`musica.txt`) |
| Sua música em FM | ainda não: o arquivo de FM da demo foi feito para esta música, e não há conversor aqui |
| Importar do Furnace, VGM ou XGM | ainda não |
| Efeitos do jogo por cima da música | ainda não |
| Biblioteca para SGDK | ainda não |
| PAL (50 Hz) e console de verdade | não testado |

Quem programa em assembly de 68000 pode começar por `demo/inicio.s`. Para os outros, é melhor esperar a biblioteca para SGDK.

## A ideia em uma frase

O compilador deixa cada som pronto (taxa, nota e volume), de um jeito que o 68000 consegue **somar 4 amostras com uma
instrução só**. O Z80 fica com o que ele faz bem: entregar o som ao DAC na hora certa, sem nunca ler a ROM.

## Por que os drivers atuais param em 3 vozes

O DAC do YM2612 é um só: para tocar várias amostras, alguém tem que somar. No XGM2 e no MDSDRV quem soma é o Z80, e os dois vão
até 3 vozes a ~13,3 kHz. Nessa taxa o Z80 tem ~269 ciclos por amostra, e boa parte vai só para ler a ROM, saturar e escrever no DAC.

## Como funciona

### 1. O compilador faz tudo o que dá para fazer antes

Cada combinação de *(amostra, nota, volume, voz)* que a música usa vira uma **variante** pronta:

- na taxa final (13.317 Hz), já na nota certa e no volume certo;
- em 8 bits **sem sinal**, com um deslocamento fixo por voz;
- cortada no maior tempo que ela chega a tocar, em blocos de 224 amostras.

No console não existe mais conta de volume, de nota nem de saturação. Vibrato, slide e filtro também vão gravados na variante.

### 2. A soma empacotada

Um registrador de 32 bits guarda 4 amostras. `add.l (a1)+,d0` soma as 4 de uma vez, em 14 ciclos:

```
move.l (a0)+,d0     | voz 1: 4 amostras
add.l  (a1)+,d0     | voz 2
add.l  (a2)+,d0     | voz 3
add.l  (a3)+,d0     | voz 4
move.l d0,(buf).w
```

Isso só dá certo se nenhum byte passar de 255, senão o "vai um" suja a amostra vizinha. Quem garante é o compilador: ele toca a
música inteira por dentro, acha o volume geral máximo e escolhe o deslocamento de cada voz para a soma ficar **sempre entre 0 e
255**. Por isso as amostras não podem ter sinal: um número negativo sempre geraria "vai um".

Só entram na soma as vozes que estão tocando. Uma voz parada ou calada vale sempre o mesmo número, então todas elas entram de uma vez, como uma
constante. Até 4 vozes, uma passada; de 5 a 8, duas, porque não há registradores de endereço para 8 fontes e um destino.

### 3. A entrega ao Z80

O 68000 monta o bloco na RAM dele e copia para a RAM do Z80 com `movep.l`, que grava 4 bytes pulando de 2 em 2. Os blocos ficam
intercalados dois a dois: um nos endereços pares, outro nos ímpares.

O Z80 fica parado só 8 amostras por vez, cerca de um sétimo de uma amostra. O ritmo vem do **Timer A** do YM2612
(53.267 / 4 = 13.317 Hz), então uma parada curta treme uma amostra e não atrasa a música. O registrador do DAC fica sempre escolhido:
a amostra sai logo que o timer avisa.

O tremor importa: amostra que sai atrasada também é chiado. Na primeira versão ele fazia mais ruído que o arredondamento.

**Consequência boa:** o Z80 nunca lê a ROM. Some o problema clássico de ele disputar o barramento com o DMA de vídeo.

### 4. O tempo

Um bloco = 224 amostras = 16,8 ms, um pouco mais que um quadro NTSC. Uma chamada por quadro mantém 4 blocos de reserva.
O som sai com ~50 a 65 ms de atraso.

## O que foi medido

Música de teste: 135,6 s, 8 vozes, 55 amostras, 7 ou 8 vozes soando juntas em 30% do tempo.

| | |
|---|---|
| Tudo, com FM, na demo: notas, soma, cópia e espera do barramento | **9,9%** do quadro em média, 15% com quase todas as vozes tocando (alta: **15,6%** e 22%) |
| O mesmo quando as 8 vozes eram sempre somadas | 12,0% em média (versão antiga) |
| Bytes no DAC iguais aos previstos | **1.996.745 de 1.996.745** (alta: 1.996.828 de 1.996.828) |
| Pausas maiores que 2 amostras | 2 em 2 milhões (alta: nenhuma) |
| Sons na ROM | 881 KB (207 variantes) + 10,6 KB de notas (alta: 1.809 KB) |

Medido no Genesis Plus GX. **Ainda não foi testado em console de verdade.**

## Qualidade normal ou alta

```
sh compilar-demo.sh                     # normal
QUALIDADE=alta sh compilar-demo.sh      # alta
```

Na qualidade **normal** cada som é guardado em 8 bits, então a soma carrega até 8 erros de arredondamento. Na **alta** os sons ficam em
16 bits e só a soma é arredondada para os 8 bits do DAC, que é o melhor que ele consegue. O 68000 passa a somar 2 amostras por instrução,
em vez de 4. O DAC, a taxa (13,3 kHz) e o programa do Z80 são os mesmos.

| *Mega Blast*, música inteira com FM e vídeo | Primeira versão | Normal | Alta |
|---|---|---|---|
| 68000 gasto com som, média | 9,8% | **9,9%** | **15,6%** |
| 68000 gasto com som, com quase todas as vozes | 14,5% | 15% | 22% |
| Sons na ROM | 903 KB | 903 KB | 1.810 KB |
| Sinal acima do ruído: só o arredondamento | 28,0 dB | 28,0 dB | 34,8 dB |
| Sinal acima do ruído: arredondamento + tremor | 24,5 dB | **26,9 dB** | **31,0 dB** |

Use a normal em jogo pesado e a alta em abertura, menu, demo e jogo leve. A escolha é feita ao compilar: o driver lê do arquivo `.inc` que
o compilador grava. A alta precisa de 448 bytes de RAM para montar o bloco, em vez de 224.

O ruído foi calculado pelo registro do Genesis Plus GX: o valor e a hora exata de cada byte no DAC, comparados com a soma ideal. Não é
gravação. Num console de verdade o tremor pode ser outro.


## As alternativas, comparadas na mesma música

| Caminho | ROM | 68000 | Quando usar |
|---|---|---|---|
| **Soma empacotada (este)** | 881 KB (alta: 1.809 KB); cresce com os *sons* | ~10% (alta: ~16%) | música longa, ou várias músicas com os mesmos sons |
| Misturar tudo antes, 8 bits | 1.746 KB; cresce com o *tempo* (13 KB/s) | ~0% | vinheta, abertura |
| Misturar tudo antes, 4 bits (ADPCM) | ~873 KB (6,5 KB/s) | ~0% | música curta em loop; o XGM2 já toca isso hoje |
| Somar as 8 no Z80 | menor | ~0% | não cabe a 13 kHz |

Misturar antes e **reaproveitar trechos repetidos** foi a primeira ideia, e nesta música não funcionou: de 336 trechos de 0,4 s,
324 eram diferentes. Basta uma voz mudar para o trecho inteiro ser outro. Pode valer em músicas bem mais repetitivas.

## Rodar

```
sh compilar.sh      # gera saida/megasampledk.bin (QUALIDADE=alta na frente: alta qualidade)
```

Precisa de Python 3 (numpy, scipy), `z80asm` e `binutils-m68k-linux-gnu`. A faixa verde no alto da tela é o tempo do 68000 gasto
com som.

| Arquivo | O que é |
|---|---|
| `ferramentas/compilador.py` | música + amostras → `dados.bin` |
| `driver/rom.s` | ROM de teste; a parte do driver é a rotina `som` |
| `driver/soma.s` | a soma das vozes, usada pela ROM de prova e pela demo |
| `driver/z80.asm` | programa do Z80 |
| `exemplo/` | a música (só as 8 vozes de amostra) e os sons |
| `teste/` | compara cada byte que chegou no DAC com o previsto |
| `docs/` | a página com a demo num emulador, as ROMs prontas e o vídeo |

Formato de `musica.txt`: `SMP id arquivo taxa ...` (8 bits com sinal), `AMI id nome amostra`, `LEN linhas padrões`,
`N canal padrão linha nota instrumento volume` (canais 6 a 13; nota 108 = taxa original, −1 = para; volume 0–127 nos quatro
primeiros e 0–15 nos outros).

## A demo: som e vídeo ao mesmo tempo

`demo/` é uma pequena demoscene com a *Mega Blast* completa: as 8 vozes de amostra **mais os 5 canais de FM**, com uma carga de vídeo
parecida com a de um jogo. `sh compilar-demo.sh` gera `saida/megablast.bin` (precisa também de `gcc-m68k-linux-gnu` e Pillow).

Objetos 3D cheios, túnel, estrada com deslocamento por linha, até 66 sprites, troca de cor por interrupção de linha e até 4,7 KB de DMA
por quadro. A última linha é um medidor ao vivo: % do quadro gasto com som e com vídeo, DMA por quadro e quadros perdidos.

| Medido no Genesis Plus GX, na música inteira e na volta dela | |
|---|---|
| Som: 8 amostras + FM, na interrupção de vídeo | 9,9% do quadro em média, 15% com quase todas as vozes tocando (alta: 15,6% e 22%) |
| Som + vídeo nas cenas mais pesadas | ~71 a 74% do quadro em média (alta: ~72 a 75%, com o objeto 3D atualizando um pouco menos vezes) |
| Quadros perdidos | 10 em 8.300, nas duas qualidades |
| Bytes no DAC iguais aos previstos | 1.901.673 de 1.901.673 (alta: 1.902.043 de 1.902.043) |
| Escritas de FM na ordem e no bloco certos | 29.408 de 29.408, nas duas |
| Pausas maiores que 2 amostras | 63 em 1,9 milhão, a maior com 2,8 amostras (alta: 4, a maior com 2,2) |

Conferido de novo no BlastEm, que é mais rigoroso com o tempo: 1.901.968 de 1.901.968 bytes no DAC e 29.408 de 29.408 escritas de FM
iguais na demo (alta: 1.902.251 de 1.902.251 e 29.408 de 29.408), e a ROM de prova também é 100% igual nas duas qualidades. O equilíbrio entre FM e amostras fica de 0 a 1,1 dB do projeto
original do Furnace (60 Hz a 2,5 kHz). Acima de ~5 kHz as amostras são mais abafadas que no projeto, por causa da taxa de 13,3 kHz.

A tela anda a 60 quadros por segundo. O objeto 3D usa só o tempo que sobra em cada quadro, então ele se atualiza de 20 a 25 vezes por
segundo. O FM vai para o Z80 junto com cada bloco de som, no máximo uma escrita por amostra: amostras e FM nunca saem de sincronia.

### Tamanho na ROM

A demo inteira cabe em **1 MB** (8 megabits). Nenhuma das economias abaixo muda um byte do som nem um ponto da imagem.

| | Antes | Agora |
|---|---|---|
| Amostras | 946 KB | **903 KB**: bloco igual a outro, ou igual ao silêncio, é guardado uma vez (cada som é uma corrente de trechos) |
| FM | 101 KB | **37 KB**: partes repetidas da música são guardadas uma vez; o 68000 só troca um ponteiro, nada é descompactado durante a música |
| Imagens carregadas na partida | 35 KB | **11 KB**: LZSS, descompactadas antes de a demo começar |
| Notas | 11 KB | 11 KB |

A troca é ROM por processador: cada segundo de som pronto custa 13 KB, e cada nota ou volume a mais de uma amostra é outra cópia. A *Mega
Blast* é uma vitrine, com 208 sons prontos. Num jogo, as músicas devem dividir os mesmos sons.

### ROM maior que 4 MB

O driver usa o mapeador padrão da SEGA (o do Super Street Fighter 2, cabeçalho `SEGA SSF`), até 32 MB. Ele se liga sozinho quando os sons passam
de 4 MB; para forçar, use `BANCOS=1`.

- Cada uma das 4 vozes somadas numa passada lê pela sua própria janela de 512 KB (`200000`, `280000`, `300000`, `380000`), então elas podem estar em
  4 bancos diferentes ao mesmo tempo. Entre as duas passadas, o driver escreve 4 registradores. Nenhum som é copiado para a RAM.
- O compilador nunca deixa um bloco dividido entre dois bancos. As notas, a tabela e o FM têm que ficar nos primeiros 2 MB.
- O jogo também pode usar essas janelas, fora de `msdk_som`: escreva em `msdk_janelas` os 4 bancos que ele quer, e o driver põe de volta quando acaba.
  Uma interrupção que entre durante `msdk_som` não pode ler por elas.
- Custo medido no Genesis Plus GX: de 9,9% para 10,4% do quadro (alta: de 15,6% para 16,4%). ROM de até 4 MB não paga nada.

| *Mega Blast* com os sons espalhados pela ROM inteira | Bytes no DAC iguais aos previstos |
|---|---|
| 8 MB | 100% no Genesis Plus GX, no BlastEm e no PicoDrive |
| 16 MB | 100% no BlastEm e no PicoDrive |

Para repetir: `ESPALHA=8 sh compilar-demo.sh`. Até onde vai num console de verdade depende do cartucho ou flashcart, e isso não foi testado.

### Ouvir cada canal

As setas para os lados escolhem o canal, **A** cala, **B** deixa só ele tocando (aí as setas passam pelos canais um por um) e **C** liga
todos de novo. A escolha fica na memória quando a música dá a volta.

Isso funciona porque nada vem misturado: as 8 vozes só se juntam na hora em que o 68000 soma. A voz calada continua andando, mas o 68000 soma
o silêncio dela, e por isso ela volta no ponto certo. O canal de FM é calado desligando a saída dele nos dois lados. Custa duas instruções por voz.
Num jogo, é só escrever a máscara em `msdk_mudo` (bits 0 a 7: amostras, 8 a 12: FM).

Testado no Genesis Plus GX com 20 trocas de máscara e a volta da música: 8.767 de 8.767 blocos de som iguais aos previstos (alta: 8.788 de 8.788).

## O que falta para virar driver de jogo

Na ordem. Cada etapa só fecha com o teste dela passando.

1. **Testar no console.** Rodar a ROM num Mega Drive com flashcart e gravar o som.
   *Pronto quando:* toca igual ao emulador, sem chiado novo.
2. **DMA junto.** Fazer DMA de 7 KB por quadro. O 68000 fica parado no DMA, então `som` precisa rodar fora dele.
   *Pronto quando:* os bytes no DAC continuam idênticos.
   *Situação:* funciona na demo com até 4,7 KB por quadro, no emulador. Falta testar 7 KB por quadro e o console.
3. **FM.** Só o Z80 pode escrever no YM2612, porque ele deixa o registrador do DAC selecionado. O 68000 põe pares
   (registrador, valor) numa fila na RAM do Z80, na mesma parada em que copia o som. O Z80 usa ~135 dos 269 ciclos por amostra, e
   sobra tempo para uma escrita por amostra, voltando depois ao registrador 2Ah.
   *Pronto quando:* 5 canais de FM tocam junto e o tremor do ritmo não aumenta.
   *Situação:* funciona na demo, no emulador (`demo/z80.asm`, `demo/inicio.s`). Falta testar no console.
4. **PSG.** O 68000 escreve direto em `C00011`. Nas ROMs de hoje o PSG fica **livre**: as 8 vozes saem todas pelo DAC. Próximo passo: 5 vozes no DAC e 3 no PSG, como nos arquivos da música.
5. **Efeitos do jogo.** Reservar uma ou duas vozes. O compilador trata cada efeito como uma variante e separa a faixa dela na conta
   de 0 a 255. Assim qualquer efeito pode entrar a qualquer hora sem estourar.
   *Pronto quando:* disparar todos os efeitos em qualquer ponto nunca passa de 255.
6. **Biblioteca para SGDK.** `MSDK_init`, `MSDK_play`, `MSDK_stop`, `MSDK_sfx`, `MSDK_frame` (uma vez por quadro).
7. **Entrada de VGM / XGM / Furnace.** Ler as amostras dos fluxos de DAC e de PSG e montar as vozes.
8. **Economia de ROM.** Escolher em que voz cada nota toca para repetir menos variantes; usar a mesma variante em várias músicas; meia
   taxa para graves; juntar antes duas vozes que sempre tocam juntas.
9. **Qualidade.** O que sobra é o tremor (o Z80 espera o timer em passos de 21 ciclos, e o 68000 ainda o para durante a soma) e a taxa
   de 13,3 kHz, que corta tudo acima de 6,6 kHz.
10. **PAL.** São 50 quadros por segundo: precisa de blocos maiores ou de duas chamadas em alguns quadros.

### Regras que não podem quebrar

- A soma dos 8 deslocamentos é constante. Uma voz parada lê o **silêncio dela** (o próprio deslocamento), nunca zero.
- Todo trecho de som começa em endereço par e tem tamanho múltiplo de 224 amostras. O fim de um trecho pode apontar para o próximo.
- O compilador **falha** se a soma sair de 0..255. Nunca deixar isso para o console resolver.
- Parar o Z80 pelo menor tempo possível (`PARADA` em `driver/soma.s`): toda parada treme o ritmo, e isso é chiado.
- `msdk_som` não pode entrar duas vezes: a interrupção de quadro pode chegar com ela ainda rodando (há uma trava para isso).
- Depois de mexer no driver, rodar `teste/confere.py`: tem que dar 100%, nas duas qualidades.

### Conta para mais vozes (calculado, não testado)

Cada voz tocando custa 784 ciclos por quadro, 0,6% do 68000. Com 16 vozes a soma ficaria perto de 15%. O limite passa a ser o
volume de cada voz, porque todas dividem a mesma faixa de 0 a 255.

## Teste

O teste usa o Genesis Plus GX (libretro) com `teste/registro-do-dac.patch`, que grava cada escrita no YM2612, e `teste/roda.c`, que
abre a ROM sem janela. Depois: `python3 teste/confere.py registro.log saida/soma.npy`. O patch e o `roda.c` seguem a licença do
emulador e servem só para testar; o driver não usa nada dele.

## Créditos

Projeto de Luciano Niemann ([LucNiemann](https://github.com/LucNiemann), Registro Gamer) e Daniel ([bollux78](https://github.com/bollux78)). Consultados para entender o que já existe, sem copiar código:
[SGDK / XGM2](https://github.com/Stephane-D/SGDK), de Stephane Dallongeville;
[MDSDRV](https://github.com/superctr/MDSDRV), de superctr;
[Mega PCM 2](https://github.com/vladikcomper/MegaPCM), de Vladikcomper.
A letra pequena da demo é a [font8x8](https://github.com/dhepper/font8x8), de domínio público.

## Licença

[MIT](LICENSE): pode usar em qualquer jogo, inclusive vendido, mantendo o aviso de direitos autorais. A exceção são os dois arquivos do
emulador em `teste/`, como explicado em "Teste", e o emulador da página, em `docs/emulador/`, que tem as licenças dele (GPL-3.0 e uma
de uso não comercial).
