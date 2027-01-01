; Toca os blocos prontos no DAC. Ritmo: Timer A do YM2612 (53267/4 = 13317 Hz), entao parar o Z80 por menos de uma
; amostra so treme aquela amostra e nao atrasa a musica. Gasta ~135 dos 269 ciclos por amostra: sobra para FM/PSG/efeito.
; RAM: 1600h e 1800h: quatro blocos de 224, dois a dois intercalados (e assim que o MOVEP do 68000 grava)
;      1F00h..1F03h: bloco pronto (o 68000 liga, o Z80 desliga)
        org 0
        di
        ld sp,1ff0h
        ld hl,4000h
        ld (hl),2bh             ; DAC ligado
        ld a,80h
        ld (4001h),a
        ld a,0b6h               ; som nos dois lados (canal 6, o do DAC)
        ld (4002h),a
        ld a,0c0h
        ld (4003h),a
        ld (hl),24h             ; Timer A = 1020
        ld a,0ffh
        ld (4001h),a
        ld (hl),25h
        xor a
        ld (4001h),a
        ld e,0                  ; e = bloco que vai tocar
        ld a,27h
        ld (4000h),a
        ld a,15h
        ld (4001h),a
        ld a,2ah                ; fica sempre escolhido: a amostra sai logo que o timer avisa
        ld (4000h),a
bloco:  ld d,1fh
espera: ld a,(de)               ; o 68000 ja entregou?
        or a
        jr z,espera
        ld a,e                  ; blocos 0 e 1 em 1600h, 2 e 3 em 1800h; o par comeca no byte par, o impar no impar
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
        ld a,27h
        ld (4000h),a
        ld a,15h                ; zera o aviso e deixa o timer rodando
        ld (4001h),a
        ld a,2ah
        ld (4000h),a
        inc hl
        inc hl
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
