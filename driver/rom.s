| MegaSampleDK, prova: 8 vozes de amostra somadas pelo 68000 com soma empacotada (4 amostras por instrucao)
	.set	BUF,   0xFFFF8000		| bloco em montagem (224 bytes)
	.set	VOZ,   0xFFFF8100		| 8 x (ponteiro.l, blocos que faltam.w, livre.w)
	.set	POSI,  0xFFFF8140		| ponteiro das notas
	.set	LINHA, 0xFFFF8144		| linhas que faltam.w
	.set	BLOC,  0xFFFF8146		| blocos ate a proxima linha.w
	.set	VEZ,   0xFFFF8148		| qual dos quatro blocos do Z80 preencher.w
	.set	DADOS, 0x10000
	.include "dados.inc"
| ---- ROM maior que 4 MB (mapeador da SEGA, o do Super Street Fighter 2): cada voz de uma passada da soma le por uma janela de 512 KB.
| A troca custa so escrever 4 registradores por passada. O jogo pode usar as janelas fora de msdk_som: ele guarda em msdk_janelas
| os bancos que quer em 200000, 280000, 300000 e 380000, e o driver poe de volta quando acaba.
	.set	BANC,  0xFFFF816A		| banco de cada voz neste bloco (8 bytes)
	.set	msdk_janelas, 0xFFFF8172	| 4 bytes
	.set	JANELA, 0xA130F9		| F9, FB, FD, FF
	.macro	TROCA	de
	move.b	(\de).w,JANELA
	move.b	(\de+1).w,JANELA+2
	move.b	(\de+2).w,JANELA+4
	move.b	(\de+3).w,JANELA+6
	.endm
	.macro	ARRUMA				| na partida: tudo em ordem, como num cartucho de 4 MB
	move.l	#0x04050607,(msdk_janelas).w
	move.b	#1,0xA130F3
	move.b	#2,0xA130F5
	move.b	#3,0xA130F7
	TROCA	msdk_janelas
	.endm
	.macro	BANCO				| d0 = endereco na ROM (ate 32 MB) -> endereco na janela d5; o banco vai para (a1)+
	move.l	%d0,%d4
	swap	%d4
	lsr.w	#3,%d4
	move.b	%d4,(%a1)+
	andi.l	#0x7FFFF,%d0
	add.l	%d5,%d0
	addi.l	#0x80000,%d5
	btst	#22,%d5
	beq.s	8f
	move.l	#0x200000,%d5
8:
	.endm
	.text
	.org	0
	.long	0x00FFFE00, inicio
	.rept	62
	.long	erro
	.endr
	.if	BANCOS
	.ascii	"SEGA SSF        "
	.else
	.ascii	"SEGA MEGA DRIVE "
	.endif
	.ascii	"(C)RG   2026.DEC"
	.ascii	"MEGASAMPLEDK - PROVA DE 8 AMOSTRAS              "
	.ascii	"MEGASAMPLEDK - PROVA DE 8 AMOSTRAS              "
	.ascii	"GM 00000000-00"
	.word	0
	.ascii	"J               "
	.long	0, 0x1FFFFF, 0xFF0000, 0xFFFFFF
	.fill	64,1,32
	.ascii	"JUE             "
	.org	0x200
erro:	bra	erro
inicio:	move.w	#0x2700,%sr
	move.b	0xA10001,%d0
	andi.b	#15,%d0
	beq.s	1f
	move.l	#0x53454741,0xA14000	| TMSS
1:	lea	0xC00004,%a5
	tst.w	(%a5)
	lea	vdp(%pc),%a0
	moveq	#(vdpf-vdp)/2-1,%d0
2:	move.w	(%a0)+,(%a5)
	dbra	%d0,2b
	move.l	#0x40000000,(%a5)		| apaga a VRAM
	move.w	#0x7FFF,%d0
3:	move.w	#0,0xC00000
	dbra	%d0,3b
	move.w	#0x100,0xA11200			| programa do Z80
	move.w	#0x100,0xA11100
4:	btst	#0,0xA11100
	bne.s	4b
	lea	0xA00000,%a1
	move.w	#0x1FFF,%d0
5:	move.b	#0,(%a1)+
	dbra	%d0,5b
	lea	z80(%pc),%a0
	lea	0xA00000,%a1
	move.w	#z80f-z80-1,%d0
6:	move.b	(%a0)+,(%a1)+
	dbra	%d0,6b
	move.w	#0,0xA11200
	moveq	#40,%d0
7:	dbra	%d0,7b
	move.w	#0,0xA11100
	move.w	#0x100,0xA11200
	.if	BANCOS
	ARRUMA
	.endif
	move.w	#0,(VEZ).w
	bsr	comeca
	bsr	som				| comeca com tres blocos de reserva
	bsr	som
	bsr	som
quadro:	btst	#3,1(%a5)			| (aqui iria o jogo) espera o quadro
	beq.s	quadro
8:	btst	#3,1(%a5)
	bne.s	8b
	move.l	#0xC0000000,(%a5)		| a faixa verde na tela mostra o tempo gasto
	move.w	#0x00C0,0xC00000
	bsr	som
	move.l	#0xC0000000,(%a5)
	move.w	#0,0xC00000
	bra.s	quadro

| ---- volta a musica para o comeco
comeca:	move.l	DADOS+4,(POSI).w
	move.w	DADOS+8,(LINHA).w
	move.w	#0,(BLOC).w
	lea	(VOZ).w,%a0
	moveq	#7,%d0
1:	clr.l	(%a0)+
	clr.l	(%a0)+
	dbra	%d0,1b
	rts

| ---- uma vez por quadro: se o Z80 liberou um bloco, prepara o proximo
som:	lea	0xA01F00,%a1
	adda.w	(VEZ).w,%a1
	move.w	#0x100,0xA11100
1:	btst	#0,0xA11100
	bne.s	1b
	move.b	(%a1),%d0
	move.w	#0,0xA11100
	tst.b	%d0
	bne	sai
| notas: a cada 6 blocos le uma linha
	subq.w	#1,(BLOC).w
	bpl.s	vozes
	move.w	#5,(BLOC).w
	subq.w	#1,(LINHA).w
	bpl.s	2f
	bsr	comeca
	move.w	#5,(BLOC).w
	subq.w	#1,(LINHA).w
2:	movea.l	(POSI).w,%a0
	movea.l	DADOS+12,%a2
	lea	(VOZ).w,%a1
	move.w	(%a0)+,%d1			| um bit por voz com nota nova
	moveq	#7,%d2
3:	lsr.w	#1,%d1
	bcc.s	4f
	move.w	(%a0)+,%d0
	lsl.w	#3,%d0
	move.l	0(%a2,%d0.w),(%a1)		| endereco e tamanho da variante (0 = para)
	move.l	4(%a2,%d0.w),4(%a1)		| blocos.w e proximo trecho.w
4:	addq.l	#8,%a1
	dbra	%d2,3b
	move.l	%a0,(POSI).w
| de onde cada voz le este bloco (acabou o som: le o silencio dela)
vozes:	lea	(VOZ).w,%a4
	movea.l	DADOS,%a3
	movea.l	DADOS+12,%a6
	lea	-32(%sp),%sp
	movea.l	%sp,%a2
	.if	BANCOS
	lea	(BANC).w,%a1
	move.l	#0x200000,%d5
	.endif
	moveq	#7,%d2
1:	move.l	%a3,%d0
	tst.w	4(%a4)
	bne.s	5f
	move.w	6(%a4),%d1			| acabou o trecho: o som continua em outro? (0 = nao)
	beq.s	2f
	move.l	0(%a6,%d1.w),(%a4)
	move.l	4(%a6,%d1.w),4(%a4)
5:	subq.w	#1,4(%a4)
	move.l	(%a4),%d0
	addi.l	#224,(%a4)
2:
	.if	BANCOS
	BANCO
	.endif
	move.l	%d0,(%a2)+
	lea	224(%a3),%a3
	addq.l	#8,%a4
	dbra	%d2,1b
| ---- a soma: 4 amostras por instrucao. nunca passa de um byte para o outro porque o compilador garantiu 0..255
	.if	BANCOS
	TROCA	BANC
	.endif
	.set	k,0
	movem.l	(%sp)+,%a0-%a3
	.rept	56
	move.l	(%a0)+,%d0
	add.l	(%a1)+,%d0
	add.l	(%a2)+,%d0
	add.l	(%a3)+,%d0
	move.l	%d0,(BUF+k).w
	.set	k,k+4
	.endr
	.if	BANCOS
	TROCA	BANC+4
	.endif
	movem.l	(%sp)+,%a0-%a3
	lea	0xA01600,%a4
	move.w	(VEZ).w,%d0
	moveq	#1,%d1
	and.w	%d0,%d1
	adda.w	%d1,%a4
	andi.w	#2,%d0
	lsl.w	#8,%d0
	adda.w	%d0,%a4
	lea	0xA11100,%a6
	.set	k,0
	.rept	7
	.set	j,k
	.rept	8
	move.l	(%a0)+,%d0
	add.l	(%a1)+,%d0
	add.l	(%a2)+,%d0
	add.l	(%a3)+,%d0
	add.l	%d0,(BUF+j).w
	.set	j,j+4
	.endr
	move.w	#0x100,(%a6)			| para o Z80 so por ~32 bytes (meia amostra)
9:	btst	#0,(%a6)
	bne.s	9b
	.rept	8
	move.l	(BUF+k).w,%d0
	movep.l	%d0,k*2(%a4)
	.set	k,k+4
	.endr
	move.w	#0,(%a6)
	.endr
	.if	BANCOS
	TROCA	msdk_janelas
	.endif
	lea	0xA01F00,%a1
	adda.w	(VEZ).w,%a1
	move.w	#0x100,(%a6)
9:	btst	#0,(%a6)
	bne.s	9b
	move.b	#1,(%a1)
	move.w	#0,(%a6)
	addq.w	#1,(VEZ).w
	andi.w	#3,(VEZ).w
sai:	rts
vdp:	.word	0x8004,0x8144,0x8230,0x8300,0x8407,0x8578,0x8600,0x8700,0x8800,0x8900,0x8AFF,0x8B00,0x8C81,0x8D3F,0x8E00,0x8F02,0x9001,0x9100,0x9200
vdpf:
z80:	.incbin	"z80.bin"
z80f:	.even
	.org	DADOS
	.incbin	"dados.bin"
