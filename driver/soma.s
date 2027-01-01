| MegaSampleDK: prepara um bloco. Entra em "vozes", sai em "somado". Usado pela prova (driver/rom.s) e pela demo (demo/inicio.s).
| So as vozes que estao tocando sao somadas: as paradas valem sempre o mesmo numero (o silencio de cada uma), que entra de uma vez
| so, em d7. Com ate 4 vozes a conta e feita numa passada; de 5 a 8, em duas. O Z80 so para por instantes, PARADA amostras de cada vez.
| ALTA = 1 (QUALIDADE=alta no compilador): os sons sao de 16 bits, e cada instrucao soma 2 amostras em vez de 4. O bloco em montagem
| tem 448 bytes, e a copia para o Z80 pega so o byte de cima de cada soma: o MOVEP le um byte sim, um nao.
| Antes de incluir: BANCOS, ALTA, COM_FM (1 = ha canais calados em d3 e escritas de FM em PRONTO) e o endereco DADOS.
	.set	TB, 224 << ALTA			| bytes de um bloco de som
	.ifndef	PARADA
	.set	PARADA, 8			| amostras por parada do Z80 (8 ou 16). quanto mais curta a parada, menos o ritmo treme, e o tremor tambem e chiado
	.endif
	.macro	PARA				| para o Z80 (d5 = 0x100)
	move.w	%d5,(%a6)
9:	btst	#0,(%a6)
	bne.s	9b
	.endm
	.macro	COPIA				| PARADA amostras para o Z80: ja estao em d0..d3 (em alta, as somas de 16 bits estao no bloco)
	.if	ALTA
	movep.l	-2*PARADA(%a5),%d0
	movep.l	-2*PARADA+8(%a5),%d1
	.if	PARADA > 8
	movep.l	-2*PARADA+16(%a5),%d2
	movep.l	-2*PARADA+24(%a5),%d3
	.endif
	.endif
	PARA
	movep.l	%d0,0(%a4)
	movep.l	%d1,8(%a4)
	.if	PARADA > 8
	movep.l	%d2,16(%a4)
	movep.l	%d3,24(%a4)
	.endif
	move.w	%d4,(%a6)			| solta (d4 = 0)
	lea	2*PARADA(%a4),%a4
	.endm
	.macro	VOZES	n, r			| soma em r as proximas 4 amostras (2, em alta) de n vozes
	.if	\n > 0
	add.l	(%a0)+,\r
	.endif
	.if	\n > 1
	add.l	(%a1)+,\r
	.endif
	.if	\n > 2
	add.l	(%a2)+,\r
	.endif
	.if	\n > 3
	add.l	(%a3)+,\r
	.endif
	.endm
	.macro	DEUMA	n, r			| passada unica: silencio das paradas + n vozes
	move.l	%d7,\r
	VOZES	\n, \r
	.endm
	.macro	DEDUAS	n, r			| segunda passada: mais n vozes por cima do que a primeira deixou no bloco
	.if	ALTA
	move.l	(%a0)+,\r
	.else
	move.l	(%a5)+,\r
	add.l	(%a0)+,\r
	.endif
	.if	\n > 1
	add.l	(%a1)+,\r
	.endif
	.if	\n > 2
	add.l	(%a2)+,\r
	.endif
	.if	\n > 3
	add.l	(%a3)+,\r
	.endif
	.endm
	.macro	PASSADA	faz, n, guarda		| soma PARADA amostras, entrega, e assim ate o fim do bloco
	moveq	#224/PARADA-1,%d6
	moveq	#0,%d4
	move.w	#0x100,%d5
1:	.if	ALTA
	.rept	PARADA/2
	\faz	\n, %d0
	\guarda	%d0,(%a5)+
	.endr
	.else
	\faz	\n, %d0
	\faz	\n, %d1
	.if	PARADA > 8
	\faz	\n, %d2
	\faz	\n, %d3
	.endif
	.endif
	COPIA
	dbra	%d6,1b
	bra	pronto
	.endm
	.macro	UMA	n
	PASSADA	DEUMA, \n, move.l
	.endm
	.macro	DUAS	n
	PASSADA	DEDUAS, \n, add.l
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
	addi.l	#TB,(%a4)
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
	.if	ALTA
6:	add.w	(%a3),%d7
	.else
6:	add.b	(%a3),%d7
	.endif
7:	lea	TB(%a3),%a3
	addq.l	#8,%a4
	dbra	%d2,1b
	.if	ALTA == 0
	move.b	%d7,%d0				| o mesmo byte nas 4 posicoes (em alta, a mesma palavra nas 2)
	lsl.w	#8,%d7
	move.b	%d0,%d7
	.endif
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
	cmpi.w	#4,%d6
	bhi	duas
	.if	BANCOS
	TROCA	BANC
	.endif
	movem.l	(%sp),%a0-%a3
	lea	32(%sp),%sp
	add.w	%d6,%d6
	add.w	%d6,%d6
	jmp	1f(%pc,%d6.w)
1:	bra.w	uma0
	bra.w	uma1
	bra.w	uma2
	bra.w	uma3
	bra.w	uma4
| ---- a soma: 4 amostras por instrucao (2, em alta). nunca passa de uma para a outra porque o compilador garantiu o limite
| primeira passada: as vozes alem da quarta, para o bloco, sem parar o Z80. a segunda soma sempre 4: assim as paradas ficam espacadas
	.macro	ANTES	n
	moveq	#6,%d5
1:	.rept	8 << ALTA
	DEUMA	\n, %d0
	move.l	%d0,(%a5)+
	.endr
	dbra	%d5,1b
	bra	segunda
	.endm
duas:	.if	BANCOS
	TROCA	BANC+4
	.endif
	movem.l	16(%sp),%a0-%a3
	subq.w	#5,%d6
	beq	antes1
	subq.w	#1,%d6
	beq	antes2
	subq.w	#1,%d6
	beq	antes3
	moveq	#6,%d5				| todas tocando: nao ha silencio para somar
1:	.rept	8 << ALTA
	move.l	(%a0)+,%d0
	add.l	(%a1)+,%d0
	add.l	(%a2)+,%d0
	add.l	(%a3)+,%d0
	move.l	%d0,(%a5)+
	.endr
	dbra	%d5,1b
segunda:
	lea	(BUF).w,%a5
	.if	BANCOS
	TROCA	BANC
	.endif
	movem.l	(%sp),%a0-%a3
	lea	32(%sp),%sp
	DUAS	4
antes1:	ANTES	1
antes2:	ANTES	2
antes3:	ANTES	3
uma0:	UMA	0
uma1:	UMA	1
uma2:	UMA	2
uma3:	UMA	3
uma4:	UMA	4
pronto:	lea	0xA01F00,%a1			| avisa o Z80 que o bloco esta pronto
	adda.w	(VEZ).w,%a1
	PARA
	.if	COM_FM
	move.b	(PRONTO).w,(%a1)
	.else
	move.b	#1,(%a1)
	.endif
	move.w	%d4,(%a6)
	.if	BANCOS
	TROCA	msdk_janelas
	.endif
	addq.w	#1,(VEZ).w
	andi.w	#3,(VEZ).w
somado:
