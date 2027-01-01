; MegaSampleDK com FM: toca os blocos no DAC e, entre uma amostra e outra, faz no maximo uma escrita de FM.
; O FM de cada bloco vem junto com ele, entao os dois nunca saem de sincronia. ~215 dos 269 ciclos por amostra no pior caso.
; RAM: 0A00h, 0D00h, 1000h, 1300h: lista de FM de cada bloco (porta 0/2, registrador, valor)
;      1600h e 1800h: quatro blocos de 224 amostras, dois a dois intercalados
;      1F00h..1F03h: 0 = livre; n+1 = pronto, com n escritas de FM
        org 0
        di
        ld sp,1ff0h
        ld de,4000h
        ld hl,inicio
        ld b,(fim-inicio)/3
liga:   ld e,(hl)               ; DAC ligado, som nos dois lados, teclas soltas, Timer A = 1020
        inc hl
        ld a,(hl)
        inc hl
        ld (de),a
        inc e
        ld a,(hl)
        inc hl
        nop
        ld (de),a
        ld a,8
pausa:  dec a
        jr nz,pausa
        djnz liga
        ld a,2ah
        ld (4000h),a
        ld e,0                  ; e = bloco que vai tocar
bloco:  ld d,1fh
espera: ld a,(de)
        or a
        jr z,espera
        dec a
        ex af,af'
        ld a,e
        add a,a
        add a,e
        add a,0ah
        exx
        ld h,a
        ld l,0
        ld d,40h
        ex af,af'
        ld c,a                  ; c' = escritas de FM deste bloco, hl' = lista, d' = YM2612
        exx
        ld a,e
        and 2
        add a,16h
        ld h,a
        ld a,e
        and 1
        ld l,a
        ld b,224
        ld c,e                  ; guarda o numero do bloco: de olha o timer
        ld de,4000h
amostra: ld a,(de)               ; Timer A venceu? (volta curta, de 21 ciclos: quanto antes perceber, menos o ritmo treme)
        rrca
        jp nc,amostra
        ld a,(hl)               ; primeiro o som: o registrador do DAC ja esta escolhido
        ld (4001h),a
        ld a,27h                ; zera o aviso e deixa o timer rodando
        ld (4000h),a
        ld a,15h
        ld (4001h),a
        inc hl
        inc hl
        exx
        ld a,c
        or a
        jr z,semfm
        dec c
        ld e,(hl)
        inc hl
        ld a,(hl)
        ld (de),a
        inc e
        inc hl
        ld a,(hl)
        ld (de),a
        inc hl
semfm:  exx
        ld a,2ah
        ld (4000h),a
        djnz amostra
        ld e,c
        ld d,1fh
        xor a
        ld (de),a               ; bloco livre
        ld a,e
        inc a
        and 3
        ld e,a
        jr bloco
inicio: db 0,2bh,80h, 0,22h,0, 0,27h,0, 0,0b4h,0c0h, 0,0b5h,0c0h, 0,0b6h,0c0h, 2,0b4h,0c0h, 2,0b5h,0c0h, 2,0b6h,0c0h
        db 0,28h,0, 0,28h,1, 0,28h,2, 0,28h,4, 0,28h,5, 0,28h,6, 0,24h,0ffh, 0,25h,0, 0,27h,15h
fim:
