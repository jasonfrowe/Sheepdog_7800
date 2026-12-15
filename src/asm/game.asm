; The game's calls into the music (asm/sound.asm, in bank 7): bank 7
; switched in at $8000 and back. The NMI's snd_tick does the same
; (sheepdog.bas's userinterrupt).

MUSIC_BANK = 6     ; bank 7, for $8000
BANKSEL  = $8000   ; SuperGame: the bank at $8000
m_save   = $7190   ; (the cart's RAM) the bank that was in

; start song A, unless it's playing already
mus_call
    pha
    jsr mus_in
    pla
    jsr mus_ensure
    jmp mus_out
; the music off
mus_off
    jsr mus_in
    jsr mus_stop
    jmp mus_out
; effect A (sfx.asm's SFX_*) on the TIA
sfx_call
    pha
    jsr mus_in
    pla
    jsr sfx
    jmp mus_out
; the player's start: the POKEYs found, the effects on
mus_boot
    jsr mus_in
    jsr snd_init
    lda #1
    sta sfx_on
    lda #0
    sta mus_ptrans
    lda #$3F
    sta mus_pmask
    jmp mus_out
mus_in
    lda currentbank
    sta m_save
    lda #MUSIC_BANK
    sta currentbank
    sta BANKSEL
    rts
mus_out
    lda m_save
    sta currentbank
    sta BANKSEL
    rts
