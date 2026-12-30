| MegaSampleDK: prepara um bloco. Entra em "vozes", sai em "somado". Usado pela prova (driver/rom.s) e pela demo (demo/inicio.s).
| So as vozes que estao tocando sao somadas: as paradas valem sempre o mesmo numero (o silencio de cada uma), que entra de uma vez
| so, em d7. Com ate 4 vozes a conta e feita numa passada; de 5 a 8, em duas.
| Antes de incluir: BANCOS, COM_FM (1 = ha canais calados em d3 e escritas de FM em PRONTO) e o endereco DADOS.
	.macro	PARA				| para o Z80
	move.w	#0x100,(%a6)
9:	btst	#0,(%a6)
	bne.s	9b
	.endm
	.macro	COPIA				| 32 amostras para o Z80, parado por menos de uma amostra
	movem.l	-32(%a5),%d0-%d5
	PARA
	movep.l	%d0,0(%a4)
	movep.l	%d1,8(%a4)
	movep.l	%d2,16(%a4)
	movep.l	%d3,24(%a4)
	movep.l	%d4,32(%a4)
	movep.l	%d5,40(%a4)
	movem.l	-8(%a5),%d0-%d1
	movep.l	%d0,48(%a4)
	movep.l	%d1,56(%a4)
	tst.w	%d6				| na ultima parada, avisa o Z80 que o bloco esta pronto
	bne.s	8f
	lea	0xA01F00,%a1
	adda.w	(VEZ).w,%a1
	.if	COM_FM
	move.b	(PRONTO).w,(%a1)
	.else
	move.b	#1,(%a1)
	.endif
8:	move.w	#0,(%a6)
	lea	64(%a4),%a4
	.endm
	.macro	VOZES	n			| soma em d0 as proximas 4 amostras de n vozes
	.if	\n > 0
	add.l	(%a0)+,%d0
	.endif
	.if	\n > 1
	add.l	(%a1)+,%d0
	.endif
	.if	\n > 2
	add.l	(%a2)+,%d0
	.endif
	.if	\n > 3
	add.l	(%a3)+,%d0
	.endif
	.endm
	.macro	UMA	n			| passada unica: n vozes + silencio das outras
	moveq	#6,%d6
1:	.rept	8
	.if	\n > 0
	move.l	%d7,%d0
	VOZES	\n
	move.l	%d0,(%a5)+
	.else
	move.l	%d7,(%a5)+
	.endif
	.endr
	COPIA
	dbra	%d6,1b
	bra	pronto
	.endm
	.macro	DUAS	n			| segunda passada: mais n vozes por cima do que ja esta no bloco
	moveq	#6,%d6
1:	.rept	8
	move.l	(%a0)+,%d0
	.if	\n > 1
	add.l	(%a1)+,%d0
	.endif
	.if	\n > 2
	add.l	(%a2)+,%d0
	.endif
	.if	\n > 3
	add.l	(%a3)+,%d0
	.endif
	add.l	%d0,(%a5)+
	.endr
	COPIA
	dbra	%d6,1b
	bra	pronto
	.endm

vozes:	lea	(VOZ).w,%a4
	movea.l	DADOS,%a3
	movea.l	DADOS+12,%a5
	lea	-32(%sp),%sp
	movea.l	%sp,%a2
	.if	BANCOS
	lea	(BANC).w,%a1
	move.l	#0x200000,%d5
	.endif
	moveq	#0,%d6				| quantas tocam
	moveq	#0,%d7				| soma do silencio das outras
	moveq	#7,%d2
1:	tst.w	4(%a4)
	bne.s	5f
	move.w	6(%a4),%d1			| acabou o trecho: o som continua em outro? (0 = nao)
	beq.s	2f
	move.l	0(%a5,%d1.w),(%a4)
	move.l	4(%a5,%d1.w),4(%a4)
5:	subq.w	#1,4(%a4)
	move.l	(%a4),%d0
	addi.l	#224,(%a4)
	.if	COM_FM
	lsr.w	#1,%d3				| calada: vale o silencio dela, mas o ponteiro ja andou
	bcs.s	6f
	.endif
	.if	BANCOS
	BANCO
	.endif
	move.l	%d0,(%a2)+
	addq.w	#1,%d6
	bra.s	7f
2:	.if	COM_FM
	lsr.w	#1,%d3
	.endif
6:	add.b	(%a3),%d7
7:	lea	224(%a3),%a3
	addq.l	#8,%a4
	dbra	%d2,1b
	move.b	%d7,%d0				| o mesmo byte nas 4 posicoes
	lsl.w	#8,%d7
	move.b	%d0,%d7
	move.w	%d7,%d0
	swap	%d7
	move.w	%d0,%d7
	lea	0xA01600,%a4			| lugar do bloco na RAM do Z80
	move.w	(VEZ).w,%d0
	moveq	#1,%d1
	and.w	%d0,%d1
	adda.w	%d1,%a4
	andi.w	#2,%d0
	lsl.w	#8,%d0
	adda.w	%d0,%a4
	lea	0xA11100,%a6
	lea	(BUF).w,%a5
	.if	BANCOS
	TROCA	BANC
	.endif
	movem.l	(%sp)+,%a0-%a3
	cmpi.w	#4,%d6
	bhi.s	duas
	lea	16(%sp),%sp
	add.w	%d6,%d6
	add.w	%d6,%d6
	jmp	1f(%pc,%d6.w)
1:	bra.w	uma0
	bra.w	uma1
	bra.w	uma2
	bra.w	uma3
	bra.w	uma4
| ---- a soma: 4 amostras por instrucao. nunca passa de um byte para o outro porque o compilador garantiu 0..255
duas:	moveq	#6,%d5
	subq.w	#8,%d6
	bne.s	2f
1:	.rept	8				| todas tocando: nao ha silencio para somar
	move.l	(%a0)+,%d0
	add.l	(%a1)+,%d0
	add.l	(%a2)+,%d0
	add.l	(%a3)+,%d0
	move.l	%d0,(%a5)+
	.endr
	dbra	%d5,1b
	bra.s	3f
2:	.rept	8
	move.l	%d7,%d0
	VOZES	4
	move.l	%d0,(%a5)+
	.endr
	dbra	%d5,2b
3:	lea	(BUF).w,%a5
	.if	BANCOS
	TROCA	BANC+4
	.endif
	movem.l	(%sp)+,%a0-%a3
	add.w	%d6,%d6				| -3..0 -> 1 a 4 vozes
	add.w	%d6,%d6
	jmp	duas4j(%pc,%d6.w)
	bra.w	duas1
	bra.w	duas2
	bra.w	duas3
duas4j:	DUAS	4
duas3:	DUAS	3
duas2:	DUAS	2
duas1:	DUAS	1
uma0:	UMA	0
uma1:	UMA	1
uma2:	UMA	2
uma3:	UMA	3
uma4:	UMA	4
pronto:	.if	BANCOS
	TROCA	msdk_janelas
	.endif
	addq.w	#1,(VEZ).w
	andi.w	#3,(VEZ).w
somado:
