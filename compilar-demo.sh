#!/bin/sh
# QUALIDADE=alta sh compilar-demo.sh: menos chiado, com mais ROM e mais 68000
# Demo com video. Alem do que compilar.sh pede: gcc-m68k-linux-gnu e python3-pil
set -e
cd "$(dirname "$0")"; mkdir -p saida
GANHOS=1,.1675 BASE=0x18000 python3 ferramentas/compilador.py exemplo/musica.txt saida/dados-demo.bin saida/soma-demo.npy | tee saida/som.txt
python3 demo/fm.py exemplo/musica-fm.bin saida/fm.bin "$(sed -n 's/^escala \([0-9.]*\).*/\1/p' saida/som.txt)" 1.5
python3 demo/graficos.py saida
z80asm -o saida/zf.bin demo/z80.asm
m68k-linux-gnu-as -m68000 -I saida -I driver -o saida/inicio.o demo/inicio.s
m68k-linux-gnu-as -m68000 -o saida/graficos.o saida/graficos.s
m68k-linux-gnu-gcc -m68000 -O2 -fomit-frame-pointer -ffreestanding -fno-builtin -fno-pic -fno-stack-protector -fno-tree-loop-distribute-patterns -Wall -Wno-builtin-declaration-mismatch -I saida -c -o saida/demo.o demo/demo.c
m68k-linux-gnu-ld --no-check-sections --no-warn-rwx-segments --no-warn-execstack -T demo/demo.ld -o saida/demo.elf saida/inicio.o saida/demo.o saida/graficos.o
m68k-linux-gnu-objcopy -O binary -j .text -j .rodata -j .dados saida/demo.elf saida/megablast.bin
python3 - <<'P'
f='saida/megablast.bin'; d=bytearray(open(f,'rb').read()); z=1<<20
while z<len(d): z*=2
d+=bytes(z-len(d)); d[0x1a4:0x1a8]=(len(d)-1).to_bytes(4,'big')
d[0x18e:0x190]=(sum(int.from_bytes(d[i:i+2],'big') for i in range(512,len(d),2))&0xffff).to_bytes(2,'big')
open(f,'wb').write(d); print(f,len(d)//1024,'KB')
P
