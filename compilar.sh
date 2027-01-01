#!/bin/sh
# QUALIDADE=alta sh compilar.sh: menos chiado, com mais ROM e mais 68000
# precisa de: python3 com numpy e scipy, z80asm, binutils-m68k-linux-gnu   (Debian/Ubuntu: apt install z80asm binutils-m68k-linux-gnu python3-numpy python3-scipy)
set -e
cd "$(dirname "$0")"; mkdir -p saida
python3 ferramentas/compilador.py exemplo/musica.txt saida/dados.bin saida/soma.npy
z80asm -o saida/z80.bin driver/z80.asm
m68k-linux-gnu-as -m68000 -I saida -I driver -o saida/rom.o driver/rom.s
m68k-linux-gnu-ld -Ttext=0 -e 0 --no-check-sections -o saida/rom.elf saida/rom.o
m68k-linux-gnu-objcopy -O binary -j .text saida/rom.elf saida/megasampledk.bin
python3 - <<'P'
f='saida/megasampledk.bin'; d=bytearray(open(f,'rb').read()); z=1<<20
while z<len(d): z*=2
d+=bytes(z-len(d)); d[0x1a4:0x1a8]=(len(d)-1).to_bytes(4,'big')
d[0x18e:0x190]=(sum(int.from_bytes(d[i:i+2],'big') for i in range(512,len(d),2))&0xffff).to_bytes(2,'big')
open(f,'wb').write(d); print(f,len(d)//1024,'KB')
P
