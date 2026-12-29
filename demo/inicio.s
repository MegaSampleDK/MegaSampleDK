| MegaSampleDK, demo: cabecalho, partida, interrupcoes e a rotina de som (8 amostras + FM)
	.include "fm.inc"
	.include "dados-demo.inc"
	.set	BUF,   0xFFFF8000		| bloco em montagem (224 bytes)
	.set	VOZ,   0xFFFF8100		| 8 x (ponteiro.l, blocos que faltam.w, proximo trecho.w)
	.set	POSI,  0xFFFF8140
	.set	LINHA, 0xFFFF8144
	.set	BLOC,  0xFFFF8146
	.set	VEZ,   0xFFFF8148
	.set	POSF,  0xFFFF814A		| ponteiro do FM.l
	.set	TRECHO,0xFFFF8160		| proximo trecho do FM.l
	.set	FALTAM,0xFFFF8164		| tiques que faltam neste trecho.w
	.set	VAZIOS,0xFFFF8166		| blocos sem FM que faltam.w
	.set	ESCR,  0xFFFF8180		| as escritas de FM deste bloco, prontas para o Z80 (ate 125 x 3 bytes)
	.set	PRONTO,0xFFFF8154		| aviso que o Z80 vai ler: escritas de FM + 1.b
	.set	MUDOF, 0xFFFF8158		| msdk_mudo que o FM ja obedeceu.w
	.set	PANS,  0xFFFF815A		| lado de cada canal de FM que a musica pediu (6 bytes; o ultimo e do canal 6, que e o DAC)
	.set	OCUP,  0xFFFF8176		| msdk_som esta rodando.b
	.globl	msdk_evento, msdk_linha, msdk_mudo
	.set	msdk_mudo,   0xFFFF8156		| .w: canais calados (bits 0-7 amostras, 8-12 FM); vale ate alguem mudar, a volta da musica nao mexe
	.set	msdk_evento, 0xFFFF8150		| .w: notas deste bloco (bits 0-7 amostras, 8-12 FM); quem le zera
	.set	msdk_linha,  0xFFFF8152		| .w: linha da musica (0 .. total-1)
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
	.globl	msdk_janelas
	.section .vetores,"ax"
	.long	0x00FFFE00, inicio
	.rept	26
	.long	erro
	.endr
	.long	hint, erro, vint, erro
	.rept	32
	.long	erro
	.endr
	.if	BANCOS
	.ascii	"SEGA SSF        "
	.else
	.ascii	"SEGA MEGA DRIVE "
	.endif
	.ascii	"(C)MSDK 2026.DEC"
	.ascii	"MEGA BLAST - MEGASAMPLEDK DEMO                  "
	.ascii	"MEGA BLAST - MEGASAMPLEDK DEMO                  "
	.ascii	"GM 00000000-00"
	.word	0
	.ascii	"J               "
	.long	0, 0x1FFFFF, 0xFF0000, 0xFFFFFF
	.fill	64,1,32
	.ascii	"JUE             "
	.text
erro:	bra	erro
inicio:	move.w	#0x2700,%sr
	move.b	0xA10001,%d0
	andi.b	#15,%d0
	beq.s	1f
	move.l	#0x53454741,0xA14000
1:	tst.w	0xC00004
	lea	0xFF0000,%a0			| zera a RAM
	move.w	#0x3F7F,%d0
2:	clr.l	(%a0)+
	dbra	%d0,2b
	move.w	#0x100,0xA11200
	move.w	#0x100,0xA11100
4:	btst	#0,0xA11100
	bne.s	4b
	lea	0xA00000,%a1
	move.w	#0x1FFF,%d0
5:	move.b	#0,(%a1)+
	dbra	%d0,5b
	lea	z80,%a0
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
	jsr	main
	bra	erro

	.globl	hint_ptr
hint:	move.l	%a0,-(%sp)			| uma cor de fundo a cada 8 linhas
	movea.l	hint_ptr,%a0
	move.l	#0xC0000000,0xC00004
	move.w	(%a0)+,0xC00000
	move.l	%a0,hint_ptr
	movea.l	(%sp)+,%a0
	rte
vint:	movem.l	%d0-%d7/%a0-%a6,-(%sp)
	jsr	quadro_vint
	movem.l	(%sp)+,%d0-%d7/%a0-%a6
	rte

	.globl	msdk_comeca, msdk_som, limpa_fb
msdk_comeca:
	move.w	#0,(VEZ).w
	move.l	#0xC0C0C0C0,(PANS).w
	move.b	#0xC0,(PANS+4).w
	clr.w	(msdk_mudo).w
	sf	(OCUP).w
	clr.w	(MUDOF).w
volta:	move.l	dados+4,(POSI).w
	move.w	dados+8,(LINHA).w
	move.w	#0,(BLOC).w
	move.w	#-1,(msdk_linha).w
	move.l	#fm+FM_TRECHOS,(TRECHO).w
	clr.w	(FALTAM).w
	clr.w	(VAZIOS).w
	lea	(VOZ).w,%a0
	moveq	#7,%d0
1:	clr.l	(%a0)+
	clr.l	(%a0)+
	dbra	%d0,1b
	rts

| ---- uma vez por quadro: se o Z80 liberou um bloco, prepara o proximo
	.macro	PEGA				| para o Z80
	move.w	#0x100,(%a6)
9:	btst	#0,(%a6)
	bne.s	9b
	.endm
	.macro	SOLTA
	move.w	#0,(%a6)
	.endm
msdk_som:
	tst.b	(OCUP).w			| a interrupcao de quadro pode chegar com o som ainda rodando: nao pode entrar duas vezes
	beq.s	1f
	rts
1:	st	(OCUP).w
	movem.l	%d2-%d7/%a2-%a6,-(%sp)
	lea	0xA11100,%a6
	lea	0xA01F00,%a1
	adda.w	(VEZ).w,%a1
	PEGA
	move.b	(%a1),%d0
	SOLTA
	tst.b	%d0
	bne	sai
| notas: a cada 6 blocos le uma linha
	subq.w	#1,(BLOC).w
	bpl	fmja
	move.w	#5,(BLOC).w
	subq.w	#1,(LINHA).w
	bpl.s	2f
	bsr	volta
	move.w	#5,(BLOC).w
	subq.w	#1,(LINHA).w
2:	addq.w	#1,(msdk_linha).w
	movea.l	(POSI).w,%a0
	movea.l	dados+12,%a2
	lea	(VOZ).w,%a1
	move.w	(%a0)+,%d1
	or.w	%d1,(msdk_evento).w
	moveq	#7,%d2
3:	lsr.w	#1,%d1
	bcc.s	4f
	move.w	(%a0)+,%d0
	lsl.w	#3,%d0
	move.l	0(%a2,%d0.w),(%a1)
	move.l	4(%a2,%d0.w),4(%a1)		| blocos.w e proximo trecho.w
4:	addq.l	#8,%a1
	dbra	%d2,3b
	move.l	%a0,(POSI).w
| ---- o FM deste bloco. fm.py guarda cada tique uma vez: a musica e uma lista de trechos (posicao, tiques) que apontam para eles.
| tique: 128+n = n+1 blocos sem FM; senao n escritas, eventos e n x (numero do registrador, valor)
fmja:	moveq	#0,%d0				| eventos
	moveq	#0,%d1				| escritas
	moveq	#0,%d5				| mexer nos lados?
	lea	(ESCR).w,%a1
	move.w	(msdk_mudo).w,%d3
	tst.w	(VAZIOS).w
	beq.s	1f
	subq.w	#1,(VAZIOS).w
	bra	3f
1:	tst.w	(FALTAM).w
	bne.s	2f
	movea.l	(TRECHO).w,%a0
	lea	fm+FM_TIQUES,%a2
	moveq	#0,%d2
	move.w	(%a0)+,%d2
	adda.l	%d2,%a2
	move.l	%a2,(POSF).w
	move.w	(%a0)+,(FALTAM).w
	move.l	%a0,(TRECHO).w
2:	subq.w	#1,(FALTAM).w
	movea.l	(POSF).w,%a0
	move.b	(%a0)+,%d1
	bpl.s	4f
	andi.w	#0x7F,%d1
	move.w	%d1,(VAZIOS).w
	moveq	#0,%d1
	bra.s	6f
4:	move.b	(%a0)+,%d0
	lsl.w	#8,%d0
	or.w	%d0,(msdk_evento).w
	lea	fm,%a2				| tabela: porta, registrador. os numeros 0..5 sao os B4..B6 (lado de cada canal)
	lea	(PANS).w,%a3
	move.w	%d1,%d2
	bra.s	5f
7:	moveq	#0,%d0
	move.b	(%a0)+,%d0
	move.b	(%a0)+,%d6
	cmpi.w	#5,%d0
	bhi.s	8f
	move.b	%d6,0(%a3,%d0.w)		| guarda o lado que a musica pediu
	moveq	#1,%d5
8:	add.w	%d0,%d0
	move.b	0(%a2,%d0.w),(%a1)+
	move.b	1(%a2,%d0.w),(%a1)+
	move.b	%d6,(%a1)+
5:	dbra	%d2,7b
6:	move.l	%a0,(POSF).w
| canal de FM calado = som em nenhum dos lados: ele continua andando, e volta no ponto certo
3:	move.w	(MUDOF).w,%d0
	eor.w	%d3,%d0				| mudou agora?
	tst.w	%d5
	beq.s	1f
	or.w	%d3,%d0				| ou a musica mexeu no lado com algum canal calado
1:	andi.w	#0x1F00,%d0
	beq.s	3f
	lea	fm,%a2
	lea	(PANS).w,%a3
	move.w	%d3,%d0
	lsr.w	#8,%d0
	moveq	#4,%d2
1:	move.b	(%a2)+,(%a1)+
	move.b	(%a2)+,(%a1)+
	move.b	(%a3)+,%d6
	lsr.w	#1,%d0
	bcc.s	2f
	moveq	#0,%d6
2:	move.b	%d6,(%a1)+
	dbra	%d2,1b
	addq.w	#5,%d1
3:	move.w	%d3,(MUDOF).w
	move.b	%d1,(PRONTO).w
	addq.b	#1,(PRONTO).w
| vai para a lista do bloco, ate 8 escritas por parada do Z80, com um respiro entre as paradas
	lea	(ESCR).w,%a0
	move.w	(VEZ).w,%d0
	mulu.w	#0x300,%d0
	lea	0xA00A00,%a1
	adda.w	%d0,%a1
1:	tst.w	%d1
	beq.s	vozes
	moveq	#8,%d2
	cmp.w	%d2,%d1
	bcc.s	2f
	move.w	%d1,%d2
2:	sub.w	%d2,%d1
	subq.w	#1,%d2
	PEGA
3:	move.b	(%a0)+,(%a1)+
	move.b	(%a0)+,(%a1)+
	move.b	(%a0)+,(%a1)+
	dbra	%d2,3b
	SOLTA
	tst.w	%d1
	beq.s	vozes
	moveq	#50,%d0
5:	dbra	%d0,5b
	bra.s	1b
vozes:	lea	(VOZ).w,%a4
	movea.l	dados,%a3
	movea.l	dados+12,%a5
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
	move.l	0(%a5,%d1.w),(%a4)
	move.l	4(%a5,%d1.w),4(%a4)
5:	subq.w	#1,4(%a4)
	move.l	(%a4),%d0
	addi.l	#224,(%a4)
2:	lsr.w	#1,%d3				| calada: soma o silencio dela, mas o ponteiro ja andou
	bcc.s	3f
	move.l	%a3,%d0
3:
	.if	BANCOS
	BANCO
	.endif
	move.l	%d0,(%a2)+
	lea	224(%a3),%a3
	addq.l	#8,%a4
	dbra	%d2,1b
| ---- a soma: 4 amostras por instrucao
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
	PEGA
	.rept	8
	move.l	(BUF+k).w,%d0
	movep.l	%d0,k*2(%a4)
	.set	k,k+4
	.endr
	.if	k == 224			| na ultima parada, avisa que o bloco esta pronto
	lea	0xA01F00,%a1
	adda.w	(VEZ).w,%a1
	move.b	(PRONTO).w,(%a1)
	.endif
	SOLTA
	.endr
	.if	BANCOS
	TROCA	msdk_janelas
	.endif
	addq.w	#1,(VEZ).w
	andi.w	#3,(VEZ).w
sai:	movem.l	(%sp)+,%d2-%d7/%a2-%a6
	sf	(OCUP).w
	rts

| apaga os 3840 bytes do quadro 3D, do fim para o comeco
limpa_fb:
	move.l	4(%sp),%d0
	movem.l	%d2-%d7/%a2-%a6,-(%sp)
	movea.l	%d0,%a6
	lea	3840(%a6),%a6
	moveq	#0,%d0
	move.l	%d0,%d1
	move.l	%d0,%d2
	move.l	%d0,%d3
	move.l	%d0,%d4
	move.l	%d0,%d5
	move.l	%d0,%d6
	movea.l	%d0,%a0
	movea.l	%d0,%a1
	movea.l	%d0,%a2
	movea.l	%d0,%a3
	movea.l	%d0,%a4
	.rept	80
	movem.l	%d0-%d6/%a0-%a4,-(%a6)
	.endr
	movem.l	(%sp)+,%d2-%d7/%a2-%a6
	rts
| ---- contas de 32 bits que o compilador C pede (a libgcc instalada e de 68020)
	.globl	__mulsi3, __udivsi3, __umodsi3
__mulsi3:
	move.w	4(%sp),%d0
	mulu.w	10(%sp),%d0
	move.w	6(%sp),%d1
	mulu.w	8(%sp),%d1
	add.w	%d1,%d0
	swap	%d0
	clr.w	%d0
	move.w	6(%sp),%d1
	mulu.w	10(%sp),%d1
	add.l	%d1,%d0
	rts
__udivsi3:					| divisor de ate 16 bits
	move.l	%d2,-(%sp)
	move.w	14(%sp),%d1
	moveq	#0,%d0
	move.w	8(%sp),%d0
	divu.w	%d1,%d0
	move.l	%d0,%d2
	swap	%d0
	move.w	10(%sp),%d2
	divu.w	%d1,%d2
	move.w	%d2,%d0
	move.l	(%sp)+,%d2
	rts
__umodsi3:
	move.w	10(%sp),%d1
	moveq	#0,%d0
	move.w	4(%sp),%d0
	divu.w	%d1,%d0
	move.w	6(%sp),%d0
	divu.w	%d1,%d0
	clr.w	%d0
	swap	%d0
	rts
| ---- 3D: uma borda. aresta(destino, x em 16.16, passo em 16.16, linhas)
	.globl	aresta, pinta
aresta:	movea.l	4(%sp),%a0
	movem.l	8(%sp),%d0-%d1
	move.w	18(%sp),%a1			| linhas, em pares
	move.l	%d2,-(%sp)
	move.w	%a1,%d2
	lsr.w	#1,%d2
	bcc.s	2f
	swap	%d0
	move.w	%d0,(%a0)+
	swap	%d0
	add.l	%d1,%d0
	bra.s	2f
1:	swap	%d0
	move.w	%d0,(%a0)+
	swap	%d0
	add.l	%d1,%d0
	swap	%d0
	move.w	%d0,(%a0)+
	swap	%d0
	add.l	%d1,%d0
2:	dbra	%d2,1b
	move.l	(%sp)+,%d2
	rts
| ---- 3D: pinta entre as bordas. pinta(primeira linha, esquerda, direita, linhas, cor em 32 bits)
| tabelas de 8 bytes por x: t_esq = mascara.l, coluna em bytes.w; t_dir = o mesmo para x-1
	.set	COL, 80*4
pinta:	movem.l	%d2-%d7/%a2-%a6,-(%sp)
	movem.l	48(%sp),%a0-%a2			| linha, esquerda, direita
	move.w	62(%sp),%d6
	move.l	64(%sp),%d7
	lea	t_esq,%a4
	lea	t_dir,%a5
	subq.w	#1,%d6
	bmi	9f
1:	move.w	(%a1)+,%d0
	move.w	(%a2)+,%d1
	cmp.w	%d0,%d1
	ble	8f
	lsl.w	#3,%d0
	lsl.w	#3,%d1
	move.l	0(%a4,%d0.w),%d2
	move.w	4(%a4,%d0.w),%d4
	lea	0(%a0,%d4.w),%a3
	move.l	0(%a5,%d1.w),%d3
	move.w	4(%a5,%d1.w),%d5
	sub.w	%d4,%d5
	beq.s	7f
	move.l	(%a3),%d4
	eor.l	%d7,%d4
	and.l	%d2,%d4
	eor.l	%d4,(%a3)
	lea	0(%a3,%d5.w),%a6		| ultima coluna
	lea	COL(%a3),%a3
	cmpa.l	%a6,%a3
	beq.s	3f
2:	move.l	%d7,(%a3)
	lea	COL(%a3),%a3
	cmpa.l	%a6,%a3
	bne.s	2b
3:	move.l	(%a3),%d4
	eor.l	%d7,%d4
	and.l	%d3,%d4
	eor.l	%d4,(%a3)
8:	addq.l	#4,%a0
	dbra	%d6,1b
9:	movem.l	(%sp)+,%d2-%d7/%a2-%a6
	rts
7:	and.l	%d3,%d2				| comeca e acaba na mesma coluna
	move.l	(%a3),%d4
	eor.l	%d7,%d4
	and.l	%d2,%d4
	eor.l	%d4,(%a3)
	addq.l	#4,%a0
	dbra	%d6,1b
	bra.s	9b
	.section .rodata
z80:	.incbin	"zf.bin"
z80f:	.even
fm:	.incbin	"fm-rom.bin"
	.even
	.section .dados,"a"
dados:	.incbin	"dados-demo.bin"
