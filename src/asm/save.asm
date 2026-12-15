; The best times, one a field, kept on a SaveKey (savekey.asm). 13 bytes at
; SV_ADDR: "SD", the minutes (NFIELDS of them, $FF: none yet), the seconds,
; and a checksum. No SaveKey, or none saved there yet: no best times, and
; they're kept only till the power's off.
;
;   sv_load  the best times from the SaveKey (or none)
;   sv_save  the best times to it

NFIELDS  = 5
SV_ADDR  = $7A00   ; (to be reserved: savekey.asm)
SV_LEN   = 13
sv_min   = $6430   ; NFIELDS: the best times' minutes ($FF: none yet)
sv_sec   = $6438   ; and seconds
sv_buf   = $6440   ; SV_LEN: as they're saved

sv_load
    ldx #NFIELDS-1
    lda #$FF
svl_c
    sta sv_min,x
    dex
    bpl svl_c
    jsr sv_point
    jsr sk_read
    bcs svl_r
    lda sv_buf
    cmp #$53           ; "S"
    bne svl_r
    lda sv_buf+1
    cmp #$44           ; "D"
    bne svl_r
    jsr sv_sum
    cmp sv_buf+SV_LEN-1
    bne svl_r
    ldx #NFIELDS-1
svl_l
    lda sv_buf+2,x
    sta sv_min,x
    lda sv_buf+2+NFIELDS,x
    sta sv_sec,x
    dex
    bpl svl_l
svl_r
    rts

sv_save
    lda #$53
    sta sv_buf
    lda #$44
    sta sv_buf+1
    ldx #NFIELDS-1
svs_l
    lda sv_min,x
    sta sv_buf+2,x
    lda sv_sec,x
    sta sv_buf+2+NFIELDS,x
    dex
    bpl svs_l
    jsr sv_sum
    sta sv_buf+SV_LEN-1
    jsr sv_point
    jmp sk_write

; the SaveKey's address, length and buffer: sv_buf
sv_point
    lda #>SV_ADDR
    sta sk_addr
    lda #<SV_ADDR
    sta sk_addr+1
    lda #SV_LEN
    sta sk_len
    lda #<sv_buf
    sta sk_buf
    lda #>sv_buf
    sta sk_buf+1
    rts

; the checksum: the bytes before it summed, EOR $A5 (a blank SaveKey's $FFs
; don't pass)
sv_sum
    lda #0
    ldx #SV_LEN-2
svm_l
    clc
    adc sv_buf,x
    dex
    bpl svm_l
    eor #$A5
    rts
