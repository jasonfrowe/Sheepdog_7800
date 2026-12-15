; The field's hazards (docs/DESIGN.md): the hiker, the wolf and the crow,
; each away, then coming, staying a while, and leaving; and the rams in the
; flock (fl_steer, fl_plot). Which a field has, and how soon they come,
; hz_init. They're in the flock's arrays after the dog (so mv_hold holds
; them at the field's edges and the fence too), and a sheep runs from them
; as from the dog (fs_hazards), but never a penned one: nothing gets the
; flock back out of the pen.
;
;   the hiker  walks from the left edge to the gate and stands in front of
;              it, which turns the sheep away; then walks off up or down
;   the wolf   comes in from the left and hunts the middle of the flock
;              still out: they bolt from it, from far off; then runs off
;   the crow   flies down from the top and circles over the flock, which
;              scatters under it; then flies off up
;   the rams   two of the flock (sheep 0 and 1) that hardly notice the dog
;              till it barks, or is right on top of them
;
; A bark near one (or the dog running right up to it, not crouched) sends
; it off at once. Timers count every 8 frames.

HIKER    = NSHEEP+1        ; their places in the flock's arrays
WOLF     = NSHEEP+2
CROW     = NSHEEP+3
HZ_HIKER = 1               ; fl_haz: the field's hazards
HZ_WOLF  = 2
HZ_CROW  = 4
HZ_RAMS  = 8
HZ_FAST  = 16              ; sooner, and a faster wolf
SHOO_BRK = 64              ; a bark sends one off from this far
SHOO_RUN = 16              ; the dog running right up to one
RAM_NEAR = 14              ; a ram's reach for the dog, till it barks
GATE_HX  = PEN_X0-20       ; where the hiker stands (a sprite's top-left)
GATE_HY  = 88
ORBIT    = 20              ; the crow's circle round the flock's middle

fl_haz   = $621A
hz_st    = $6270   ; 3: the hiker's, the wolf's, the crow's state: 0 away,
                   ; 1 coming, 2 staying, 3 leaving
hz_t     = $6273   ; 3: their timers (every 8 frames)
hz_lx    = $6276   ; 3: where it's leaving for
hz_ly    = $6279   ; 3
hz_sp    = $627C   ; 3: its speed leaving (hz_spl's index)
hz_k     = $627F   ; the one moving (0-2)
hz_tx    = $6280   ; where it's going
hz_ty    = $6281
hz_ang   = $6282   ; the crow's way round
hz_d     = $6283   ; its distance from there
hz_j     = $6284
hz_ev    = $6285   ; an effect to play (sfx.asm's SFX_*: sheepdog.bas)

; speeds (8.8 pixels a frame): hz_spl / hz_sph's index
SP_HIKE  = 0
SP_HURRY = 1
SP_WOLF  = 2
SP_WOLFF = 3
SP_RUN   = 4
SP_CROW  = 5
hz_spl   .byte <$0050, <$00C0, <$00B0, <$00D0, <$0180, <$0100
hz_sph   .byte >$0050, >$00C0, >$00B0, >$00D0, >$0180, >$0100

; a field's hazards, and their timers (8 frames): the first's wait, the
; wait between (and a random 0-63 more), how long one stays; HZ_FAST's
; waits in the second half
hz_flags .byte 0, HZ_HIKER, HZ_HIKER|HZ_WOLF, HZ_HIKER|HZ_WOLF|HZ_CROW
         .byte HZ_HIKER|HZ_WOLF|HZ_CROW|HZ_RAMS|HZ_FAST
hz_first .byte 75, 110, 150, 60, 75, 90
hz_next  .byte 150, 190, 150, 110, 130, 100
hz_stay  .byte 45, 90, 50
hz_bit   .byte HZ_HIKER, HZ_WOLF, HZ_CROW
hz_ix    .byte HIKER, WOLF, CROW
hz_reach .byte 28, 56, 24   ; how far the sheep run from them
hz_sin   .byte SFX_HIKER, SFX_WOLF, SFX_CROW              ; coming
hz_soff  .byte SFX_HIKER_OFF, SFX_WOLF_OFF, SFX_CROW_OFF  ; sent off

; ---------------------------------------------------------------------
; hz_init: field A's hazards, all away, the first on its way; hz_off: none
hz_init
    tax
    lda hz_flags,x
    sta fl_haz
    ldy #2
hi_l
    lda #0
    sta hz_st,y
    tya
    jsr hz_fast
    lda hz_first,x
    sta hz_t,y
    dey
    bpl hi_l
    rts
hz_off
    lda #0
    sta fl_haz
    sta hz_st
    sta hz_st+1
    sta hz_st+2
    rts
; X = A, or A + 3 on a fast field
hz_fast
    tax
    lda fl_haz
    and #HZ_FAST
    beq hf_x
    inx
    inx
    inx
hf_x
    rts

; ---------------------------------------------------------------------
; hz_frame: each of the field's hazards, a frame
hz_frame
    lda fl_haz
    beq hz_r
    ldx #0
hz_l
    stx hz_k
    lda hz_bit,x
    and fl_haz
    beq hz_n
    lda hz_jl,x
    sta f_t
    lda hz_jh,x
    sta f_t+1
    jsr hz_jmp
hz_n
    ldx hz_k
    inx
    cpx #3
    bne hz_l
hz_r
    rts
hz_jmp
    jmp (f_t)
hz_jl    .byte <hz_hiker, <hz_wolf, <hz_crow
hz_jh    .byte >hz_hiker, >hz_wolf, >hz_crow

; the hiker
hz_hiker
    ldx #HIKER
    lda hz_st
    bne hk_on
    jsr hz_wait
    bcc hk_r
    lda #0             ; in at the left edge
    sta fl_xh,x
    lda M_RND
    and #63
    clc
    adc #56
    jmp hz_come
hk_on
    cmp #3
    beq hk_go
    jsr hz_shoo
    bcc hk_stay
    ; off up or down, away from the dog, hurrying
    lda #SP_HURRY
    sta hz_sp
    lda dg_yh
    cmp fl_yh,x
    lda #FIELD_Y
    bcs hk_off
    lda #184
    bne hk_off
hk_stay
    lda hz_st
    cmp #2
    beq hk_at
    lda #GATE_HX       ; coming: to the gate
    sta hz_tx
    lda #GATE_HY
    sta hz_ty
    lda #SP_HIKE
    jsr hz_walk
    cmp #2
    bcs hk_r
    lda #2             ; there: it stands
    sta hz_st
    lda hz_stay
    sta hz_t
hk_r
    rts
hk_at
    lda #4             ; standing in the gate
    sta fl_fr,x
    jsr hz_tick
    bne hk_r
    lda #SP_HIKE       ; then off, up or down, whichever's nearer
    sta hz_sp
    lda fl_yh,x
    cmp #100
    lda #FIELD_Y
    bcc hk_off
    lda #184
hk_off
    sta hz_ly
    lda fl_xh,x
    sta hz_lx
    lda #3
    sta hz_st
    rts
hk_go
    jmp hz_leave

; the wolf
hz_wolf
    ldx #WOLF
    lda hz_st+1
    bne wf_on
    jsr hz_wait
    bcc wf_r
    lda #0             ; in at the left edge
    sta fl_xh,x
    lda M_RND
    and #127
    clc
    adc #32
    jsr hz_come
    lda hz_stay+1
    sta hz_t+1
wf_r
    rts
wf_on
    cmp #3
    bne wf_1
    jmp hz_leave
wf_1
    jsr hz_shoo
    bcs wf_off
    jsr hz_tick
    beq wf_off
    ; hunting: the middle of the flock still out (this side of the fence)
    lda fl_gx
    cmp #PEN_X0-24
    bcc wf_t
    lda #PEN_X0-24
wf_t
    sta hz_tx
    lda fl_gy
    sta hz_ty
    lda #HZ_FAST
    and fl_haz
    beq wf_s
    lda #SP_WOLFF-SP_WOLF
wf_s
    clc
    adc #SP_WOLF
    jmp hz_walk
wf_off
    ; off, running: left, or (the dog to its left) up or down
    lda #SP_RUN
    sta hz_sp+1
    lda #3
    sta hz_st+1
    lda dg_xh
    cmp fl_xh,x
    bcc wf_ud
    lda #0
    sta hz_lx+1
    lda fl_yh,x
    sta hz_ly+1
    rts
wf_ud
    lda fl_xh,x
    sta hz_lx+1
    lda dg_yh
    cmp fl_yh,x
    lda #FIELD_Y
    bcs wf_u
    lda #184
wf_u
    sta hz_ly+1
    rts

; the crow
hz_crow
    ldx #CROW
    lda hz_st+2
    bne cr_on
    jsr hz_wait
    bcc cr_r
    lda M_RND          ; in from the top
    and #63
    clc
    adc #16
    sta fl_xh,x
    lda M_RND
    sta hz_ang
    lda #FIELD_Y
    jsr hz_come
    lda hz_stay+2
    sta hz_t+2
cr_r
    rts
cr_on
    cmp #3
    bne cr_1
    jmp hz_leave
cr_1
    jsr hz_shoo
    bcs cr_off
    ; round the flock's middle, ORBIT away
    inc hz_ang
    lda #ORBIT
    sta T_X
    lda #0
    sta T_X+1
    sta T_Y
    sta T_Y+1
    sta T_T
    lda hz_ang
    sta T_T+1
    lda T_X
    clc
    adc fl_gx
    tay
    lda T_X+1
    adc #0             ; (0: on the field; $FF: off its left; 1: off its right)
    beq cr_x
    bmi cr_xl
    ldy #PEN_X0-12
    bne cr_x
cr_xl
    ldy #0
cr_x
    cpy #PEN_X0-12
    bcc cr_x2
    ldy #PEN_X0-12
cr_x2
    sty hz_tx
    lda T_Y
    clc
    adc fl_gy
    tay
    lda T_Y+1
    adc #0
    beq cr_y
    ldy #FIELD_Y
cr_y
    cpy #FIELD_Y
    bcs cr_y1
    ldy #FIELD_Y
cr_y1
    cpy #185
    bcc cr_y2
    ldy #184
cr_y2
    sty hz_ty
    lda #SP_CROW
    ldx #CROW
    jsr hz_walk
    lda hz_st+2
    cmp #2
    beq cr_t
    lda hz_d           ; coming: there, once it's near
    cmp #8
    bcs cr_r2
    lda #2
    sta hz_st+2
cr_r2
    rts
cr_t
    jsr hz_tick
    bne cr_r2
cr_off
    lda #SP_RUN        ; off up
    sta hz_sp+2
    lda fl_xh,x
    sta hz_lx+2
    lda #FIELD_Y
    sta hz_ly+2
    lda #3
    sta hz_st+2
    rts

; ---------------------------------------------------------------------
; away: C set when it's time to come (never once the gate's shut)
hz_wait
    lda fl_gate
    bne hw_no
    jsr hz_tick
    bne hw_no
    sec
    rts
hw_no
    clc
    rts

; the timer (hz_k's), every 8 frames: A 0 (Z) once it's run out
hz_tick
    ldy hz_k
    lda hz_t,y
    beq ht_r
    lda fl_tick
    and #7
    bne ht_1
    lda hz_t,y
    sec
    sbc #1
    sta hz_t,y
    rts
ht_1
    lda #1
ht_r
    rts

; hz_k's actor (X) in at y A (x set), coming, still; its call
hz_come
    sta fl_yh,x
    ldy hz_k
    lda hz_sin,y
    sta hz_ev
    lda #1
    sta hz_st,y
    lda #0
    sta fl_xl,x
    sta fl_yl,x
    sta fl_vxl,x
    sta fl_vxh,x
    sta fl_vyl,x
    sta fl_vyh,x
    rts

; shooed? (X the actor): C set if the dog's barked within SHOO_BRK of it,
; or run (not crouched) within SHOO_RUN; or all's penned, the gate shut
hz_shoo
    lda fl_gate
    bne hs_g
    lda dg_xh
    sec
    sbc fl_xh,x
    sta T_X
    lda #0
    sbc #0
    sta T_X+1
    lda dg_yh
    sec
    sbc fl_yh,x
    sta T_Y
    lda #0
    sbc #0
    sta T_Y+1
    lda T_LEN+1
    bne hs_n
    lda T_LEN
    ldy dg_bark
    beq hs_run
    cmp #SHOO_BRK
    bcc hs_y
hs_run
    ldy dg_b2
    bne hs_n
    cmp #SHOO_RUN
    bcc hs_y
hs_n
    clc
    rts
hs_y
    ldy hz_k           ; sent off: its call
    lda hz_soff,y
    sta hz_ev
hs_g
    sec
    rts

; leaving (hz_k's, X the actor): to (hz_lx, hz_ly) at its speed, then away
; till the next
hz_leave
    ldy hz_k
    lda hz_lx,y
    sta hz_tx
    lda hz_ly,y
    sta hz_ty
    lda hz_sp,y
    jsr hz_walk
    cmp #2
    bcs hl_r
    ldy hz_k
    lda #0
    sta hz_st,y
    tya
    jsr hz_fast
    lda M_RND
    and #63
    clc
    adc hz_next,x
    ldy hz_k
    sta hz_t,y
hl_r
    rts

; actor X toward (hz_tx, hz_ty) at speed A (hz_spl's index): A (and hz_d)
; its distance from there before the move (255: far); there within 2, it
; stops on it. Its frame: 0 1 its legs going, right; 2 3 left
hz_walk
    tay
    lda hz_spl,y
    sta f_vmax
    lda hz_sph,y
    sta f_vmax+1
    lda hz_tx
    sec
    sbc fl_xh,x
    sta T_X
    lda #0
    sbc #0
    sta T_X+1
    lda hz_ty
    sec
    sbc fl_yh,x
    sta T_Y
    lda #0
    sbc #0
    sta T_Y+1
    lda T_LEN+1
    beq hw_d
    lda #255
    bne hw_d2
hw_d
    lda T_LEN
hw_d2
    sta hz_d
    cmp #2
    bcs hw_go
    lda hz_tx          ; there
    sta fl_xh,x
    lda hz_ty
    sta fl_yh,x
    lda hz_d
    rts
hw_go
    lda T_ANG
    sta f_ang
    lda T_ANG+1
    sta f_ang+1
    lda f_vmax
    sta T_X
    lda f_vmax+1
    sta T_X+1
    lda #0
    sta T_Y
    sta T_Y+1
    lda f_ang
    sta T_T
    lda f_ang+1
    sta T_T+1
    lda T_X
    sta fl_vxl,x
    lda T_X+1
    sta fl_vxh,x
    lda T_Y
    sta fl_vyl,x
    lda T_Y+1
    sta fl_vyh,x
    ; the move, held by the edges and the fence
    lda fl_xh,x
    sta f_ox
    lda fl_yh,x
    sta f_oy
    lda fl_xl,x
    clc
    adc fl_vxl,x
    sta fl_xl,x
    lda fl_xh,x
    adc fl_vxh,x
    sta fl_xh,x
    lda fl_yl,x
    clc
    adc fl_vyl,x
    sta fl_yl,x
    lda fl_yh,x
    adc fl_vyh,x
    sta fl_yh,x
    jsr mv_hold
    ; its frame
    lda fl_tick
    lsr
    lsr
    lsr
    and #1
    ldy fl_vxh,x
    bpl hw_f
    ora #2
hw_f
    sta fl_fr,x
    lda hz_d
    rts

; ---------------------------------------------------------------------
; fs_hazards: sheep f_i (out of the pen) runs from the hazards near it, as
; from the dog: alarmed, and away the harder the closer, (reach -
; distance) x 8, added to the flight (f_fx, f_fy)
fs_hazards
    ldx f_i
    lda fl_in,x
    bne fz_r
    lda fl_haz
    beq fz_r
    ldy #2
fz_l
    sty hz_j
    lda hz_st,y
    beq fz_n
    cmp #3
    beq fz_n
    jsr fz_one
fz_n
    ldy hz_j
    dey
    bpl fz_l
fz_r
    rts
; hazard Y (it's there): within its reach, run from it
fz_one
    lda hz_reach,y
    sta f_e
    ldx hz_ix,y
    lda fl_xh,x
    sec
    sbc f_cx
    sta T_X
    lda #0
    sbc #0
    sta T_X+1
    lda fl_yh,x
    sec
    sbc f_cy
    sta T_Y
    lda #0
    sbc #0
    sta T_Y+1
    lda T_LEN+1
    bne fz_x
    lda T_LEN
    cmp f_e
    bcs fz_x
    ldx f_i
    lda #ALARM
    sta fl_al,x
    lda T_ANG+1
    eor #$80
    sta f_e+1
    lda f_e
    sec
    sbc T_LEN
    sta f_t
    lda #0
    asl f_t
    rol
    asl f_t
    rol
    asl f_t
    rol
    sta T_X+1
    lda f_t
    sta T_X
    lda #0
    sta T_Y
    sta T_Y+1
    sta T_T
    lda f_e+1
    sta T_T+1
    lda T_X
    clc
    adc f_fx
    sta f_fx
    lda T_X+1
    adc f_fx+1
    sta f_fx+1
    lda T_Y
    clc
    adc f_fy
    sta f_fy
    lda T_Y+1
    adc f_fy+1
    sta f_fy+1
fz_x
    rts
