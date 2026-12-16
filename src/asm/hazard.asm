; The field's hazards (docs/DESIGN.md): the hiker, the wolf and the crow;
; and the rams in the flock (fl_steer, fl_plot). Which a field has, and
; how soon they come, hz_init. They're in the flock's arrays after the dog
; (so mv_hold holds them at the field's edges and the fences too), and a
; sheep runs from them as from the dog (fs_hazards), but never a penned
; one: nothing gets the flock back out of the pen.
;
;   the hiker  walks in from the left to the gate and stands in front of
;              it, which turns the sheep away. A bark (or the dog running
;              into it) sends it off up or down the fence, dazed a while;
;              then it comes back. It stays all the field.
;   the wolf   comes in from the left and hunts the nearest sheep still
;              out; one it catches is stunned (fl_stun: it stands, and
;              blinks) while the wolf stands over it. A bark knocks it
;              back; the third drives it off, till the next.
;   the crow   darts about the flock, quick, and now and then lands near
;              it. A bark sends it flapping off, but it comes back; only
;              the dog reaching it while it's down drives it off, till the
;              next.
;   the rams   two of the flock (sheep 0 and 1) that hardly notice the dog
;              till it barks, or is right on top of them
;
; States (hz_st): 0 away, 1 on its way (coming, hunting, flying), 2 there
; (at the gate, over its prey, landing and down), 3 leaving (off the
; field: gone till the next), 4 knocked back (dazed, scattered). Timers
; count every 8 frames.

HIKER    = NSHEEP+1        ; their places in the flock's arrays
WOLF     = NSHEEP+2
CROW     = NSHEEP+3
HZ_HIKER = 1               ; fl_haz: the field's hazards
HZ_WOLF  = 2
HZ_CROW  = 4
HZ_RAMS  = 8
HZ_FAST  = 16              ; sooner, and a faster wolf
SHOO_BRK = 64              ; a bark reaches one this far
SHOO_RUN = 16              ; the dog running into one
TOUCH    = 12              ; the dog reaching the crow, down
RAM_NEAR = 14              ; a ram's reach for the dog, till it barks
GATE_HX  = PEN_X0-20       ; where the hiker stands (a sprite's top-left)
GATE_HY  = 88
HZ_XMAX  = PEN_X0-12       ; the hazards keep this side of the pen
DAZE     = 24              ; the hiker dazed (8 frames)
KNOCK    = 10              ; the wolf knocked back
FEED     = 10              ; the wolf over its prey
STUN     = 60              ; a caught sheep stunned (4 frames: fl_census)
WOLF_HP  = 3               ; barks to drive the wolf off
CATCH    = 6               ; the wolf this near its prey (each way) catches it
FLY      = 24              ; the crow flying before it lands (and 0-31 more)
DOWN     = 28              ; down
SCATTER  = 14              ; scattered by a bark

fl_haz   = $621A
fl_stun  = $6160   ; 24: a sheep stunned (4 frames left: fl_census)
hz_st    = $6270   ; 3: the hiker's, the wolf's, the crow's state (above)
hz_t     = $6273   ; 3: their timers (every 8 frames)
hz_lx    = $6276   ; 3: where it's going (leaving, knocked back, darting)
hz_ly    = $6279   ; 3
hz_sp    = $627C   ; 3: its speed going there (hz_spl's index)
hz_k     = $627F   ; the one moving (0-2)
hz_tx    = $6280   ; where it's going
hz_ty    = $6281
hz_ang   = $6282   ; the crow's down (not just landing)
hz_d     = $6283   ; its distance from there
hz_j     = $6284
hz_ev    = $6285   ; an effect to play (sfx.asm's SFX_*: sheepdog.bas)
hz_hit   = $6286   ; 3: the dog's run into it (once till it's clear)
hz_hp    = $6289   ; the wolf: barks still to drive it off
hz_prey  = $628A   ; its prey ($FF: none)
hz_pd    = $628B   ; the nearest found so far this round (of 8 frames)
hz_pi    = $628C   ; (and which)
hz_bx    = $628D   ; hz_away's start
hz_by    = $628E

; speeds (8.8 pixels a frame): hz_spl / hz_sph's index
SP_HIKE  = 0
SP_HURRY = 1
SP_WOLF  = 2
SP_WOLFF = 3
SP_RUN   = 4
SP_CROW  = 5
SP_FLAP  = 6
hz_spl   .byte <$0050, <$00C0, <$00D0, <$00F0, <$0180, <$0180, <$0200
hz_sph   .byte >$0050, >$00C0, >$00D0, >$00F0, >$0180, >$0180, >$0200

; a field's hazards, and their timers (8 frames): the first's wait, and
; the wait for the next after one's gone (and a random 0-63 more); HZ_FAST's
; in the second half
hz_flags .byte 0, HZ_HIKER, HZ_HIKER|HZ_WOLF, HZ_HIKER|HZ_WOLF|HZ_CROW
         .byte HZ_HIKER|HZ_WOLF|HZ_CROW|HZ_RAMS|HZ_FAST
hz_first .byte 40, 60, 50, 24, 36, 30
hz_next  .byte 60, 80, 60, 40, 50, 40
hz_bit   .byte HZ_HIKER, HZ_WOLF, HZ_CROW
hz_ix    .byte HIKER, WOLF, CROW
hz_reach .byte 28, 56, 24   ; how far the sheep run from them
hz_reach2 .byte 56, 112, 48
hz_sin   .byte SFX_HIKER, SFX_WOLF, SFX_CROW              ; coming
hz_soff  .byte SFX_HIKER_OFF, SFX_WOLF_OFF, SFX_CROW_OFF  ; barked at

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
    sta hz_hit,y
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
    lda hz_st,x        ; all penned, the gate shut: any about leave
    beq hz_go
    cmp #3
    beq hz_go
    lda fl_gate
    beq hz_go
    lda hz_ix,x
    tax
    jsr hz_gone
hz_go
    ldx hz_k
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

; ---------------------------------------------------------------------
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
    bne hk_1
    jmp hz_leave
hk_1
    cmp #4
    bne hk_2
    jsr hz_to          ; dazed: off up or down the fence, then stood
    cmp #2
    bcs hk_dz
    lda #4
    sta fl_fr,x
hk_dz
    jsr hz_tick
    bne hk_r
    lda #1             ; and back
    sta hz_st
    rts
hk_2
    jsr hz_hitp
    bcc hk_3
    ; barked at: dazed, off up or down the fence away from the dog
    lda fl_xh,x
    sta hz_lx
    lda fl_yh,x
    cmp dg_yh
    bcc hk_up
    adc #48-1          ; (C set)
    cmp #185
    bcc hk_y
    lda #184
    bne hk_y
hk_up
    sbc #48-1          ; (C clear: 48)
    bcc hk_y0
    cmp #FIELD_Y
    bcs hk_y
hk_y0
    lda #FIELD_Y
hk_y
    sta hz_ly
    lda #SP_HURRY
    sta hz_sp
    lda #DAZE
    sta hz_t
    lda #4
    sta hz_st
hk_r
    rts
hk_3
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
    rts
hk_at
    lda #4             ; standing in the gate
    sta fl_fr,x
    rts

; ---------------------------------------------------------------------
; the wolf
hz_wolf
    ldx #WOLF
    lda hz_st+1
    bne wf_on
    jsr hz_wait
    bcc wf_r
    lda #WOLF_HP
    sta hz_hp
    lda #$FF
    sta hz_prey
    sta hz_pd
    lda #0             ; in at the left edge
    sta fl_xh,x
    lda M_RND
    and #127
    clc
    adc #32
    jmp hz_come
wf_r
    rts
wf_on
    cmp #3
    bne wf_1
    jmp hz_leave
wf_1
    cmp #4
    bne wf_2
    jsr hz_to          ; knocked back
    jmp wf_tk
wf_2
    jsr hz_hitp
    bcc wf_3
    dec hz_hp          ; barked at: the last bark drives it off
    bne wf_kn
    jmp hz_gone
wf_kn
    lda #48            ; knocked back
    jsr hz_flee
    lda #SP_RUN
    sta hz_sp+1
    lda #KNOCK
    sta hz_t+1
    lda #4
    sta hz_st+1
    rts
wf_3
    lda hz_st+1
    cmp #2
    bne wf_hunt
wf_tk
    jsr hz_tick        ; over its prey (or knocked back): a while
    bne wf_r
    lda #1
    sta hz_st+1
    rts
wf_hunt
    jsr wf_look
    ; its prey, or (none) the flock's middle
    ldy hz_prey
    bmi wf_mid
    lda fl_xh,y
    ldx fl_yh,y
    jmp wf_t
wf_mid
    lda fl_gx
    ldx fl_gy
wf_t
    cmp #HZ_XMAX
    bcc wf_t1
    lda #HZ_XMAX
wf_t1
    sta hz_tx
    stx hz_ty
    ldx #WOLF
    lda #HZ_FAST
    and fl_haz
    beq wf_s
    lda #SP_WOLFF-SP_WOLF
wf_s
    clc
    adc #SP_WOLF
    jsr hz_walk
    ; caught?
    ldy hz_prey
    bmi wf_r2
    lda fl_xh,y
    sec
    sbc fl_xh,x
    clc
    adc #CATCH
    cmp #CATCH*2+1
    bcs wf_r2
    lda fl_yh,y
    sec
    sbc fl_yh,x
    clc
    adc #CATCH
    cmp #CATCH*2+1
    bcs wf_r2
    lda fl_in,y
    bne wf_r2
    lda #STUN          ; stunned, still
    sta fl_stun,y
    lda #0
    sta fl_vxl,y
    sta fl_vxh,y
    sta fl_vyl,y
    sta fl_vyh,y
    lda #$FF
    sta hz_prey
    lda #SFX_WOLF
    sta hz_ev
    lda #FEED          ; and the wolf over it a while
    sta hz_t+1
    lda #2
    sta hz_st+1
wf_r2
    rts
; its prey: an eighth of the flock a frame, the nearest still out and not
; stunned (each way's distance summed) the prey after each round
wf_look
    lda fl_tick
    and #7
    tay
wl_l
    lda fl_in,y
    ora fl_stun,y
    bne wl_n
    lda fl_xh,y
    sec
    sbc fl_xh+WOLF
    bcs wl_x
    eor #$FF
    adc #1
wl_x
    sta f_t
    lda fl_yh,y
    sec
    sbc fl_yh+WOLF
    bcs wl_y
    eor #$FF
    adc #1
wl_y
    clc
    adc f_t
    bcs wl_n
    cmp hz_pd
    bcs wl_n
    sta hz_pd
    sty hz_pi
wl_n
    tya
    clc
    adc #8
    tay
    cpy #NSHEEP
    bcc wl_l
    lda fl_tick
    and #7
    cmp #7
    bne wl_r
    lda hz_pd          ; the round's over
    cmp #$FF
    beq wl_none
    lda hz_pi
    .byte $2C          ; (bit abs: skips the lda)
wl_none
    lda #$FF
    sta hz_prey
    lda #$FF
    sta hz_pd
wl_r
    rts

; ---------------------------------------------------------------------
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
    lda #FIELD_Y
    jsr hz_come
    jmp cr_fly
cr_r
    rts
cr_on
    cmp #3
    bne cr_1
    jmp hz_leave
cr_1
    cmp #2
    bne cr_2
    lda hz_ang         ; down, and the dog's reached it: off
    beq cr_2
    jsr hz_dist
    cmp #TOUCH
    bcs cr_2
    jmp hz_gone
cr_2
    lda hz_st+2
    cmp #4
    beq cr_sc
    jsr hz_hitp
    bcc cr_3
    lda #64            ; barked at: scattered, flapping off a way
    jsr hz_flee
    lda #SP_FLAP
    sta hz_sp+2
    lda #SCATTER
    sta hz_t+2
    lda #4
    sta hz_st+2
    lda #0
    sta hz_ang
cr_sc
    jsr hz_to
    jsr cr_flap
    jsr hz_tick
    bne cr_r
    jmp cr_fly         ; and back
cr_3
    lda hz_st+2
    cmp #2
    beq cr_land
    ; flying: darting from one spot to the next round the flock
    jsr hz_to
    pha
    jsr cr_flap
    pla
    cmp #4
    bcs cr_f1
    jsr cr_dart
cr_f1
    jsr hz_tick
    bne cr_r
    lda #32            ; time to land: somewhere by the flock
    jsr cr_spot
    lda #2
    sta hz_st+2
    lda #0
    sta hz_ang
    rts
cr_land
    lda hz_ang
    bne cr_down
    jsr hz_to          ; landing
    pha
    jsr cr_flap
    pla
    cmp #2
    bcs cr_r3
    lda #1             ; down
    sta hz_ang
    lda #DOWN
    sta hz_t+2
    rts
cr_down
    lda fl_fr,x        ; still, its wings folded
    ora #1
    sta fl_fr,x
    jsr hz_tick
    beq cr_fly
cr_r3
    rts
; flying, a while, from spot to spot
cr_fly
    lda #1
    sta hz_st+2
    lda #0
    sta hz_ang
    lda M_RND
    and #31
    clc
    adc #FLY
    sta hz_t+2
cr_dart
    lda #SP_CROW
    sta hz_sp+2
    lda #64
; a spot within A/2 each way of the flock's middle, to fly to (A a
; power of 2)
cr_spot
    tay
    lsr
    sta f_t+1
    dey
    sty f_t
    lda fl_gx
    sta hz_bx
    lda fl_gy
    sta hz_by
    lda M_RND
    and f_t
    sec
    sbc f_t+1
    sta f_desx
    lda #0
    sbc #0
    sta f_desx+1
    lda M_RND
    and f_t
    sec
    sbc f_t+1
    sta f_desy
    lda #0
    sbc #0
    sta f_desy+1
    jmp ha_go
; its wings flapping, quick (its way kept)
cr_flap
    lda fl_fr,x
    and #2
    sta f_t
    lda fl_tick
    lsr
    lsr
    and #1
    ora f_t
    sta fl_fr,x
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

; hz_k's actor (X) in at y A (x set), on its way, still; its call
hz_come
    sta fl_yh,x
    ldy hz_k
    lda hz_sin,y
    sta hz_ev
    lda #1
    sta hz_st,y
    lda #0
    sta hz_hit,y
    sta fl_xl,x
    sta fl_yl,x
    sta fl_vxl,x
    sta fl_vxh,x
    sta fl_vyl,x
    sta fl_vyh,x
    rts

; hz_k's actor (X) off the field for good (till the next), running: the
; crow up, the others left
hz_gone
    ldy hz_k
    lda #SP_RUN
    sta hz_sp,y
    lda fl_xh,x
    sta hz_lx,y
    lda #FIELD_Y
    sta hz_ly,y
    cpy #2
    beq hg_1
    lda fl_yh,x
    sta hz_ly,y
    lda #0
    sta hz_lx,y
hg_1
    lda #3
    sta hz_st,y
    lda hz_soff,y
    sta hz_ev
    rts

; the dog's distance from actor X (A; 255: far), its way from it T_ANG+1
hz_dist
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
    beq hd_r
    lda #255
    rts
hd_r
    lda T_LEN
    rts

; a hit (X the actor): C set the frame the dog barks within SHOO_BRK of it,
; or runs (not crouched) into it, within SHOO_RUN (once, till it's clear
; again); its call
hz_hitp
    lda dg_xh          ; (the dog well off each way: nothing to find)
    sec
    sbc fl_xh,x
    clc
    adc #SHOO_BRK
    cmp #SHOO_BRK*2
    bcs hp_clr
    lda dg_yh
    sec
    sbc fl_yh,x
    clc
    adc #SHOO_BRK
    cmp #SHOO_BRK*2
    bcs hp_clr
    jsr hz_dist
    ldy dg_bark
    cpy #BARK
    bne hp_run
    cmp #SHOO_BRK
    bcc hp_y
hp_run
    ldy dg_b2
    bne hp_clr
    cmp #SHOO_RUN
    bcs hp_clr
    ldy hz_k
    lda hz_hit,y
    bne hp_no
hp_y
    ldy hz_k
    lda #1
    sta hz_hit,y
    lda hz_soff,y
    sta hz_ev
    sec
    rts
hp_clr
    ldy hz_k
    lda #0
    sta hz_hit,y
hp_no
    clc
    rts

; hz_k's actor (X) to go A pixels straight away from the dog (hz_dist's
; way, just found), this side of the pen: (hz_lx, hz_ly)
hz_flee
    pha
    lda fl_xh,x
    sta hz_bx
    lda fl_yh,x
    sta hz_by
    lda T_ANG+1
    eor #$80
    sta f_e+1
    pla
; A pixels from (hz_bx, hz_by) at the angle f_e+1 (ha_go: (f_desx,
; f_desy) from it), held on the field this side of the pen: hz_k's (hz_lx,
; hz_ly). (f_desx, f_desy: the dog's are done with this frame, the
; flock's not begun)
hz_away
    sta T_X
    lda #0
    sta T_X+1
    sta T_Y
    sta T_Y+1
    sta T_T
    lda f_e+1
    sta T_T+1
    lda T_X
    sta f_desx
    lda T_X+1
    sta f_desx+1
    lda T_Y
    sta f_desy
    lda T_Y+1
    sta f_desy+1
ha_go
    ldy hz_k
    lda f_desx
    clc
    adc hz_bx
    sta f_t
    lda f_desx+1
    adc #0             ; (0: on the field; $FF: off its left; 1: off its right)
    bmi ha_x0
    bne ha_xm
    lda f_t
    cmp #HZ_XMAX
    bcc ha_x1
ha_xm
    lda #HZ_XMAX
    bne ha_x1
ha_x0
    lda #0
ha_x1
    sta hz_lx,y
    lda f_desy
    clc
    adc hz_by
    sta f_t
    lda f_desy+1
    adc #0
    bmi ha_y0
    bne ha_ym
    lda f_t
    cmp #185
    bcs ha_ym
    cmp #FIELD_Y
    bcs ha_y1
ha_y0
    lda #FIELD_Y
    bne ha_y1
ha_ym
    lda #184
ha_y1
    sta hz_ly,y
    rts

; hz_k's actor (X) to (hz_lx, hz_ly) at its speed (hz_sp): hz_walk's
hz_to
    ldy hz_k
    lda hz_lx,y
    sta hz_tx
    lda hz_ly,y
    sta hz_ty
    lda hz_sp,y
    jmp hz_walk

; leaving (hz_k's, X the actor): off the field, then away till the next
hz_leave
    jsr hz_to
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
    ldx hz_ix,y        ; (off the field: out of the way)
    lda #0
    sta fl_xh,x
    sta fl_yh,x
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
; distance) x 8, added to the flight (f_fx, f_fy); but never to the right,
; toward the pen (or the hiker at the gate, the crow by it, the wolf from
; the left would drive them in)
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
    lda fl_xh,x        ; (well out of reach either way: nothing to find)
    sec
    sbc f_cx
    clc
    adc f_e
    cmp hz_reach2,y
    bcs fz_r2
    lda fl_yh,x
    sec
    sbc f_cy
    clc
    adc f_e
    cmp hz_reach2,y
    bcc fz_in
fz_r2
    rts
fz_in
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
    lda T_Y
    clc
    adc f_fy
    sta f_fy
    lda T_Y+1
    adc f_fy+1
    sta f_fy+1
    lda T_X+1          ; (never toward the pen: a hazard mustn't herd them)
    bpl fz_x
    lda T_X
    clc
    adc f_fx
    sta f_fx
    lda T_X+1
    adc f_fx+1
    sta f_fx+1
fz_x
    rts
