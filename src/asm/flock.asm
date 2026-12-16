; The flock and the dog (docs/DESIGN.md). Each sheep follows the boids'
; rules: it drifts to the middle of its neighbours (cohesion), goes their
; way (alignment) and keeps out from under their feet (separation); and it
; runs from the dog. A sheep that's run from the dog is alarmed for a while,
; and its alarm spreads to its neighbours; a calm sheep slows to a walk and
; grazes.
;
; Positions are 8.8 pixels (x: the sprite's left, 0-152, 160A pixels; y:
; its top, 16-184, lines); velocities 8.8 pixels a frame. Every sheep moves
; every frame (fl_moveall); STEER of them steer each frame, in turn
; (fl_steer), so each steers every NSHEEP / STEER frames. The math unit
; divides the sums by the neighbours counted, scales the separation, and
; the trig block gives the dog's distance and bearing, turns the flight
; from it, and holds the speeds to their limits.

NSHEEP   = 24
STEER    = 2      ; sheep steered a frame (but 1 after a frame that ran
BUSY     = 22     ; over BUSY of the RIOT's 29 ticks)
NEAR     = 24     ; a neighbour: within NEAR pixels each way
NMAX     = 6      ; neighbours counted at most
SEP      = 8      ; too close: within SEP pixels each way
K_SEP    = 24     ; separation: x (SEP - distance), in 1/256 pixels a frame
FEAR     = 28     ; the dog walking up: sheep this near step calmly away
STARTLE  = 12     ; and this near, they're startled: they scatter
FEAR_LOW = 0      ; crouched: unseen
FEAR_BRK = 80     ; a bark: an order. Those this near run straight away
K_CMD    = $70    ; from the dog, K_CMD x 2 a frame, for CMD x 4 frames
CMD      = 15
ALARM    = 120    ; frames a sheep stays alarmed after the dog's near
VRUN     = $00E0  ; top speeds: alarmed
VWALK    = $0030  ; and calm
D_RUN    = $0140  ; the dog: running
D_DIAG   = $00E3  ; (diagonally, each way)
D_SLOW   = $00A0  ; crouched
D_SLOWD  = $0071
BARK     = 40     ; frames a bark carries
EDGE     = 12     ; a sheep keeps this far off the field's edges
WANDER   = 8      ; a calm sheep's chance of a wander, each steer (in 256)
V_WANDER = $0018  ; and its speed

; the field (a sprite's top-left): x 0-152, y FIELD_Y-184
FIELD_Y  = 16
; the pen (drawn by sheepdog.bas, chars 12-17 x 3-8, a lane to its right):
; its fences, the lines a sheep's middle can't come within 4 of: up and
; down at x PEN_X0 (but for the gate, GATE_Y0-GATE_Y1) and PEN_X1, and
; across at y PEN_Y0 and PEN_Y1
PEN_X0   = 100
PEN_X1   = 140
PEN_Y0   = 56
PEN_Y1   = 136
PEN_CX   = (PEN_X0 + PEN_X1) / 2 - 4   ; its middle (a sprite's top-left)
PEN_CY   = (PEN_Y0 + PEN_Y1) / 2 - 4
GATE_Y0  = 80
GATE_Y1  = 111
; a sheep still out that's past the gate (above, below or behind the pen)
; drifts back left, K_BACK, and out of the lane behind it up or down, K_LANE
; (1/256 pixels a frame: a calm sheep walks at VWALK)
K_BACK   = $20
K_LANE   = $18

; the math unit (docs/MATHUNIT.md)
M_A      = $0430
M_B      = $0432
M_P      = $0430
M_N      = $0434
M_Q      = $0434
M_D      = $0438
M_CTRL   = $043A
M_RND    = $043E
INTIM    = $0284
T_X      = $0420
T_Y      = $0422
T_T      = $0424
T_ANG    = $0424
T_LEN    = $0426

; RAM (cart RAM, after the display lists: sheepdog.bas)
fl_xl    = $6000
fl_xh    = $6020
fl_yl    = $6040
fl_yh    = $6060
fl_vxl   = $6080
fl_vxh   = $60A0
fl_vyl   = $60C0
fl_vyh   = $60E0
fl_fr    = $6100  ; its frame (sheep0-3: bit 1 left, bit 0 grazing)
fl_al    = $6120  ; alarmed: frames left
fl_in    = $6140  ; in the pen
fl_cmx   = $6180  ; a bark's order: the way to run (x, y: signed, K_CMD
fl_cmy   = $61A0  ; long)
fl_cmt   = $61C0  ; and for how long (4 frames: fl_census)

; the dog: one past the flock in its arrays (so mv_hold moves either)
DOG      = NSHEEP
dg_xl    = fl_xl+DOG
dg_xh    = fl_xh+DOG
dg_yl    = fl_yl+DOG
dg_yh    = fl_yh+DOG
dg_vxl   = fl_vxl+DOG
dg_vxh   = fl_vxh+DOG
dg_vyl   = fl_vyl+DOG ; (dg_vxl + $40, as each y after its x)
dg_vyh   = fl_vyh+DOG
dg_fr    = $6208  ; its frame (dog0-5)
dg_joy   = $6209  ; the stick (SWCHA's high nibble: 0 pushed)
dg_b1    = $620A  ; the bark button, just pressed
dg_b2    = $620B  ; the crouch button, held
dg_bark  = $620C  ; a bark: frames left
dg_left  = $620D  ; facing left
dg_step  = $620E  ; its legs' timer
fl_next  = $620F  ; the next to steer
fl_pen   = $6210  ; sheep in the pen
fl_tick  = $6211
fl_k     = $6212  ; sheep left to steer this frame
fl_gx    = $6216  ; the flock's middle (a sprite's top-left)
fl_gy    = $6217
fl_last  = $6218  ; the RIOT timer at the end of the last frame
fl_gate  = $6219  ; the gate's shut (sheepdog.bas: all penned)
dg_push  = $6213  ; the stick's directions (1 pushed)

; the steering's working
f_i      = $6220
f_cx     = $6221
f_cy     = $6222
f_n      = $6223
f_dx     = $6224
f_dy     = $6225
f_alm    = $6226
f_sx     = $6228  ; (16 bits each from here)
f_sy     = $622A
f_ax     = $622C
f_ay     = $622E
f_px     = $6230
f_py     = $6232
f_desx   = $6234
f_desy   = $6236
f_fx     = $6238
f_fy     = $623A
f_ang    = $623C
f_vmax   = $623E
f_reach  = $6240
f_t      = $6242
f_ox     = $6244  ; a move's middle, before (x, y) and after
f_oy     = $6245
f_nx     = $6246
f_ny     = $6247
f_e      = $6248  ; (16 bits)
f_gsx    = $624A  ; the flock's x summed (16 bits)
f_gsy    = $624C
f_pen    = $624E  ; the pen's count so far
f_hr     = $624F  ; this sheep's reach for the dog (a ram's is less)
f_inx    = $6256  ; this sheep's penned

; ---------------------------------------------------------------------
; fl_init: the flock in four groups of six about the left of the field
; (each group somewhere in its quarter of it), calm; the dog at the bottom
; left
fi_gx    = $6290  ; 4: the groups' corners
fi_gy    = $6294
fi_qx    .byte 4, 40, 4, 40
fi_qy    .byte 18, 56, 100, 136
fl_init
    lda #32
    jsr fl_init_at
    ldx #3
fg_l
    lda M_RND
    and #31
    clc
    adc fi_qx,x
    sta fi_gx,x
    lda M_RND
    and #31
    clc
    adc fi_qy,x
    sta fi_gy,x
    dex
    bpl fg_l
    ldx #NSHEEP-1
fg_s
    txa
    and #3
    tay
    lda M_RND
    and #15
    clc
    adc fi_gx,y
    sta fl_xh,x
    lda M_RND
    and #15
    clc
    adc fi_gy,y
    sta fl_yh,x
    dex
    bpl fg_s
    rts
; fl_init_at: the flock scattered from line A down (the title's lower)
fl_init_at
    sta f_t
    lda #0
    sta M_CTRL
    ldx #DOG
fi_l
    lda M_RND
    and #63
    clc
    adc #8
    sta fl_xh,x
    lda M_RND
    and #127
    clc
    adc f_t
    sta fl_yh,x
    lda #0
    sta fl_xl,x
    sta fl_yl,x
    sta fl_vxl,x
    sta fl_vxh,x
    sta fl_vyl,x
    sta fl_vyh,x
    sta fl_al,x
    sta fl_in,x
    sta fl_stun,x
    sta fl_cmt,x
    lda M_RND
    and #3
    sta fl_fr,x
    dex
    bpl fi_l
    lda #0
    ldx #15
fi_d
    sta dg_fr,x
    dex
    bpl fi_d
    sta fl_gate
    sta f_pen          ; (fl_tick 0 too: the census starts afresh)
    lda #39            ; the middle, till it's counted: where they're put
    sta fl_gx
    lda f_t
    clc
    adc #63
    sta fl_gy
    lda #16
    sta dg_xh
    lda #168
    sta dg_yh
    rts

; ---------------------------------------------------------------------
; fl_frame: a frame: the dog moves, STEER sheep steer, all of them move
fl_frame
    inc fl_tick
    jsr dg_move
    jsr hz_frame
    lda INTIM          ; (timing: tools/emu/flocktest.lua)
    sta $6410
    ; as many as there's time for: fewer if the last frame ran long
    ; (sheepdog.bas: the RIOT timer, 1024 cycles a tick, started at the
    ; top of its loop; fl_last its INTIM at the end of the last frame)
    ldy #STEER
    lda fl_last
    cmp #256-BUSY
    bcs ff_s
    ldy #1
ff_s
    sty fl_k
ff_l
    ldx fl_next
    jsr fl_steer
    ldx fl_next
    inx
    cpx #NSHEEP
    bcc ff_n
    ldx #0
ff_n
    stx fl_next
    dec fl_k
    bne ff_l
    lda $0284
    sta $6411
    jmp fl_moveall

; ---------------------------------------------------------------------
; fl_steer: sheep X turns toward where it wants to go
fl_steer
    stx f_i
    lda fl_stun,x      ; stunned (by the wolf: hazard.asm): stood still
    beq fs_go
    lda #0
    sta fl_vxl,x
    sta fl_vxh,x
    sta fl_vyl,x
    sta fl_vyh,x
    rts
fs_go
    lda fl_xh,x
    sta f_cx
    lda fl_yh,x
    sta f_cy
    lda #0
    sta f_n
    sta f_alm
    ldy #15
fs_z
    sta f_sx,y
    dey
    bpl fs_z

    ; its neighbours: those within NEAR each way, NMAX at most. A penned
    ; sheep minds only the penned (nothing draws it back out through the
    ; gate, nor alarms it); one still out minds them all
    lda fl_in,x
    sta f_inx
    ldy #NSHEEP-1
fs_l
    cpy f_i
    beq fs_next
    lda f_inx
    beq fs_all
    lda fl_in,y
    beq fs_next
fs_all
    lda fl_xh,y
    sec
    sbc f_cx
    bcs fs_xp
    cmp #256-NEAR
    bcc fs_next
    bcs fs_xok
fs_xp
    cmp #NEAR+1
    bcs fs_next
fs_xok
    sta f_dx
    lda fl_yh,y
    sec
    sbc f_cy
    bcs fs_yp
    cmp #256-NEAR
    bcc fs_next
    bcs fs_yok
fs_yp
    cmp #NEAR+1
    bcs fs_next
fs_yok
    sta f_dy
    jsr fs_one
    lda f_n
    cmp #NMAX
    beq fs_done
fs_next
    dey
    bpl fs_l
fs_done

    ; the dog. Crouched, it's not seen at all; walking, those near step
    ; calmly away (closer still, startled, they scatter); a bark is an
    ; order: those in reach run straight away from it a while. A ram
    ; heeds only a bark (and takes no alarm from the others: f_hr)
    ldx f_i
    lda #FEAR
    cpx #2
    bcs fs_rr1
    lda fl_haz
    and #HZ_RAMS
    beq fs_rr0
    lda #RAM_NEAR
    .byte $2C          ; (bit abs: skips the lda)
fs_rr0
    lda #FEAR
fs_rr1
    sta f_hr
    lda dg_bark
    bne fs_look
    lda dg_b2
    bne fs_hid
    lda f_hr
    cmp #RAM_NEAR
    beq fs_hid
fs_look
    ; a penned sheep doesn't see the dog through the fences: past the gate
    ; and not in the pen (fetching one from round it doesn't stir the pen)
    lda f_inx
    beq fs_see
    lda dg_xh
    cmp #PEN_X0-8
    bcc fs_see
    cmp #PEN_X1-8
    bcs fs_hid
    lda dg_yh
    cmp #PEN_Y0+1
    bcc fs_hid
    cmp #PEN_Y1-8
    bcc fs_see
fs_hid
    jmp fs_nofear
fs_see
    lda dg_xh
    sec
    sbc f_cx
    sta T_X
    lda #0
    sbc #0
    sta T_X+1
    lda dg_yh
    sec
    sbc f_cy
    sta T_Y
    lda #0
    sbc #0
    sta T_Y+1
    lda T_ANG+1
    eor #$80           ; away from it
    sta f_ang
    lda #0
    sta f_fx
    sta f_fx+1
    sta f_fy
    sta f_fy+1
    lda T_LEN+1
    bne fs_hid
    lda T_LEN
    sta f_t+1
    ldx f_i
    ldy dg_bark
    beq fs_dwk
    cmp #FEAR_BRK
    bcs fs_hid
    ; a bark: alarmed, and ordered away (fs_cmd)
    lda #ALARM
    sta fl_al,x
    lda #K_CMD
    jsr fs_vec
    lda T_X
    sta fl_cmx,x
    lda T_Y
    sta fl_cmy,x
    lda #CMD
    sta fl_cmt,x
    jmp fs_des
fs_dwk
    cmp #STARTLE
    bcs fs_push
    ; startled: alarmed, running off any way from it
    lda #ALARM
    sta fl_al,x
    lda M_RND
    and #63
    sec
    sbc #32
    clc
    adc f_ang
    sta f_ang
    lda #$C0
    jsr fs_vec
    lda T_X
    sta f_fx
    lda T_X+1
    sta f_fx+1
    lda T_Y
    sta f_fy
    lda T_Y+1
    sta f_fy+1
    jmp fs_des
fs_push
    cmp f_hr
    bcc fs_pu1
    jmp fs_nofear
fs_pu1
    ; walked up on: a calm step away, (reach - distance) x 2 (at most
    ; about half a walk: it's slow work without a bark)
    lda f_hr
    sec
    sbc f_t+1
    asl
    jsr fs_vec
    lda T_X
    sta f_fx
    lda T_X+1
    sta f_fx+1
    lda T_Y
    sta f_fy
    lda T_Y+1
    sta f_fy+1
fs_nofear
    ; a neighbour's alarm spreads, a little weaker (but not to a ram, its
    ; reach RAM_NEAR)
    ldx f_i
    lda f_hr
    cmp #RAM_NEAR
    beq fs_des
    lda f_alm
    sec
    sbc #24
    bcc fs_des
    cmp fl_al,x
    bcc fs_des
    sta fl_al,x

fs_des
    jsr fs_hazards     ; (and from the field's hazards: hazard.asm)
    ; where it wants to go. Alarmed: to the middle of its neighbours (x 8:
    ; a frightened flock bunches), their way, out from under their feet,
    ; toward the middle of the flock still out (x 1/2: a straggler comes back;
    ; a penned sheep toward the pen's middle instead: it settles), away from
    ; the dog. Calm: all that a quarter as keen, and now and then a wander
    lda #0
    sta f_desx
    sta f_desx+1
    sta f_desy
    sta f_desy+1
    lda f_n
    beq fs_nonb
    ldx #0             ; the middle (f_sx / n), x 8
    jsr fs_mean
    ldy #3
    jsr fs_shl
    ldx #0
    jsr fs_add
    ldx #2
    jsr fs_mean
    ldy #3
    jsr fs_shl
    ldx #2
    jsr fs_add
    ldx #4             ; their way (f_ax / n)
    jsr fs_mean
    ldx #0
    jsr fs_add
    ldx #6
    jsr fs_mean
    ldx #2
    jsr fs_add
    ldx #8             ; the separation, x K_SEP
    jsr fs_sep
    ldx #0
    jsr fs_add
    ldx #10
    jsr fs_sep
    ldx #2
    jsr fs_add
fs_nonb
    ldx f_i            ; penned: to the pen's middle (one still out keeps
    lda fl_in,x        ; to its neighbours only, so the groups stay apart)
    beq fs_mid
    lda #PEN_CX
    ldy #PEN_CY
fs_mid2
    sty f_dy
    ldx #0
    jsr fs_pull
    lda f_dy
    sec
    sbc f_cy
    ldx #2
    jsr fs_pull1
fs_mid
    ldx f_i
    lda fl_al,x
    bne fs_flee
    ldx #0
    jsr fs_quarter
    ldx #2
    jsr fs_quarter
    lda M_RND
    cmp #WANDER
    bcs fs_flee
    lda #<V_WANDER     ; a wander: a step a random way
    sta T_X
    lda #>V_WANDER
    sta T_X+1
    lda #0
    sta T_Y
    sta T_Y+1
    sta T_T
    lda M_RND
    sta T_T+1
    lda T_X
    sta f_fx
    lda T_X+1
    sta f_fx+1
    lda T_Y
    sta f_fy
    lda T_Y+1
    sta f_fy+1
fs_flee
    jsr fs_cmd
    jsr fs_pen
    lda f_fx
    sta f_t
    lda f_fx+1
    ldx #0
    jsr fs_add16
    lda f_fy
    sta f_t
    lda f_fy+1
    ldx #2
    jsr fs_add16
    ; and off the field's edges: within EDGE of one, pushed away, x K_EDGE
    ; a pixel closer
    lda f_cx
    ldy #0
    jsr fs_edge
    lda f_cy
    sec
    sbc #FIELD_Y
    ldy #2
    jsr fs_edge

    ; turn toward it: v += (want - v) / 2
    ldx f_i
    lda f_desx
    sec
    sbc fl_vxl,x
    sta f_t
    lda f_desx+1
    sbc fl_vxh,x
    jsr fs_half
    clc
    adc fl_vxl,x
    sta fl_vxl,x
    lda f_t+1
    adc fl_vxh,x
    sta fl_vxh,x
    lda f_desy
    sec
    sbc fl_vyl,x
    sta f_t
    lda f_desy+1
    sbc fl_vyh,x
    jsr fs_half
    clc
    adc fl_vyl,x
    sta fl_vyl,x
    lda f_t+1
    adc fl_vyh,x
    sta fl_vyh,x

    ; no faster than it can go (alarmed or calm)
    lda #<VWALK
    sta f_vmax
    lda #>VWALK
    sta f_vmax+1
    lda fl_al,x
    beq fs_cap
    lda #<VRUN
    sta f_vmax
    lda #>VRUN
    sta f_vmax+1
fs_cap
    lda fl_vxl,x
    sta T_X
    lda fl_vxh,x
    sta T_X+1
    lda fl_vyl,x
    sta T_Y
    lda fl_vyh,x
    sta T_Y+1
    lda T_LEN
    sta f_t
    lda T_LEN+1
    sta f_t+1
    lda T_ANG
    sta f_ang
    lda T_ANG+1
    sta f_ang+1
    lda f_vmax
    cmp f_t
    lda f_vmax+1
    sbc f_t+1
    bcs fs_frame       ; (vmax >= its speed)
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
    lda f_vmax
    sta f_t
    lda f_vmax+1
    sta f_t+1

fs_frame
    ; its frame: which way it faces (kept if it's hardly moving), grazing
    ; when it's slow
    lda fl_fr,x
    and #2
    sta f_dx
    lda fl_vxh,x
    bmi fs_fl
    bne fs_fr
    lda fl_vxl,x
    cmp #12
    bcc fs_fk
fs_fr
    lda #0
    sta f_dx
    beq fs_fk
fs_fl
    cmp #$FF
    bne fs_fl2
    lda fl_vxl,x
    cmp #256-12
    bcs fs_fk
fs_fl2
    lda #2
    sta f_dx
fs_fk
    lda f_t+1
    bne fs_walk
    lda f_t
    cmp #$14
    bcs fs_walk
    lda f_dx
    ora #1
    sta f_dx
fs_walk
    lda f_dx
    sta fl_fr,x
    rts

; a neighbour (Y; f_dx, f_dy its offset): counted, summed; too close, pushed
; away from
fs_one
    inc f_n
    ldx #0
    lda f_dx
    bpl fo_1
    dex
fo_1
    clc
    adc f_sx
    sta f_sx
    txa
    adc f_sx+1
    sta f_sx+1
    ldx #0
    lda f_dy
    bpl fo_2
    dex
fo_2
    clc
    adc f_sy
    sta f_sy
    txa
    adc f_sy+1
    sta f_sy+1
    lda fl_vxl,y
    clc
    adc f_ax
    sta f_ax
    lda fl_vxh,y
    adc f_ax+1
    sta f_ax+1
    lda fl_vyl,y
    clc
    adc f_ay
    sta f_ay
    lda fl_vyh,y
    adc f_ay+1
    sta f_ay+1
    lda fl_al,y
    cmp f_alm
    bcc fo_3
    sta f_alm
fo_3
    ; too close (both ways within SEP): pushed apart along each
    lda f_dx
    jsr fo_abs
    cmp #SEP
    bcs fo_r
    lda f_dy
    jsr fo_abs
    cmp #SEP
    bcs fo_r
    lda f_dx
    ldx #0
    jsr fo_push
    lda f_dy
    ldx #2
fo_push
    ; A the offset: pushed by SEP - |offset|, away (from the same spot:
    ; the lower numbered one one way, the other the other)
    pha
    jsr fo_abs
    eor #$FF
    sec
    adc #SEP           ; SEP - |offset|
    sta f_t
    pla
    bmi fo_plus
    bne fo_minus
    cpy f_i
    bcc fo_plus
fo_minus
    lda f_px,x
    sec
    sbc f_t
    sta f_px,x
    lda f_px+1,x
    sbc #0
    sta f_px+1,x
fo_r
    rts
fo_plus
    lda f_px,x
    clc
    adc f_t
    sta f_px,x
    lda f_px+1,x
    adc #0
    sta f_px+1,x
    rts
; |A| (A signed)
fo_abs
    ora #0
    bpl fo_a
    eor #$FF
    clc
    adc #1
fo_a
    rts

; f_sx + X (16 bits, signed) / the neighbours: A its low byte, f_t+1 its
; high
fs_mean
    lda #1
    sta M_CTRL
    lda f_sx,x
    sta M_N
    lda f_sx+1,x
    sta M_N+1
    and #$80
    beq fm_1
    lda #$FF
fm_1
    sta M_N+2
    sta M_N+3
    lda f_n
    sta M_D
    lda #0
    sta M_D+1
    lda M_Q+1
    sta f_t+1
    lda M_Q
    rts

; f_px + X - 8 (the separation, 16 bits) x K_SEP: A its low byte, f_t+1
; its high
fs_sep
    lda #1
    sta M_CTRL
    lda f_sx,x
    sta M_A
    lda f_sx+1,x
    sta M_A+1
    lda #K_SEP
    sta M_B
    lda #0
    sta M_B+1
    lda M_P+1
    sta f_t+1
    lda M_P
    rts

; f_desx + X += (A - f_cx) / 2: the pull to the middle, x (or with
; fs_pull1, A the y offset already, carry its borrow)
fs_pull
    sec
    sbc f_cx
fs_pull1
    sta f_t
    lda #0
    sbc #0
    jsr fs_half
    lda f_t+1
    jmp fs_add16

; the pen's pull on a sheep still out (into f_fx, f_fy): past the gate
; (above, below or behind the pen), back left, and out of the lane behind it
; toward the nearer end
fs_pen
    ldx f_i
    lda fl_in,x
    bne pn_r
    lda f_cx
    cmp #PEN_X0        ; (its middle past the gatepost)
    bcc pn_r
    cmp #PEN_X1-8
    bcs pn_lane
    lda f_cy
    cmp #PEN_Y0-4
    bcc pn_back
    cmp #PEN_Y1-4
    bcc pn_r           ; (in the pen, not counted yet)
pn_back
    lda #256-K_BACK
    ldx #0
    jmp pn_add
pn_lane
    lda #256-K_BACK
    ldx #0
    jsr pn_add
    lda f_cy
    cmp #PEN_CY
    lda #K_LANE
    bcs pn_dn
    lda #256-K_LANE
pn_dn
    ldx #2
; f_fx + X += A (signed)
pn_add
    ldy #0
    cmp #$80
    bcc pn_p
    dey
pn_p
    clc
    adc f_fx,x
    sta f_fx,x
    tya
    adc f_fx+1,x
    sta f_fx+1,x
pn_r
    rts

; (T_X, T_Y): A (0-255) at the angle f_ang
fs_vec
    sta T_X
    lda #0
    sta T_X+1
    sta T_Y
    sta T_Y+1
    sta T_T
    lda f_ang
    sta T_T+1
    rts

; a bark's order (fl_cmx, fl_cmy), while it lasts, x 2 into the flight
fs_cmd
    ldx f_i
    lda fl_cmt,x
    beq fc_r0
    lda fl_cmy,x
    pha
    lda fl_cmx,x
    ldx #0
    jsr fc_ad1
    pla
    ldx #2
fc_ad1
    ldy #0
    asl
    bcc fc_p
    dey
fc_p
    clc
    adc f_fx,x
    sta f_fx,x
    tya
    adc f_fx+1,x
    sta f_fx+1,x
fc_r0
    rts

; a push off the edges: A the position from the low edge (0 to the high
; edge's FIELD_W or FIELD_H, Y 0 or 2), into f_desx + Y
fs_edge
    cmp #EDGE
    bcs fe_hi
    eor #$FF           ; EDGE - A, up
    sec
    adc #EDGE
    jsr fe_k
    clc
    adc f_desx,y
    sta f_desx,y
    lda f_t+1
    adc f_desx+1,y
    sta f_desx+1,y
    rts
fe_hi
    sec
    sbc fe_far,y       ; A - (the far edge - EDGE), down
    bcc fe_r
    jsr fe_k
    sta f_t
    lda f_desx,y
    sec
    sbc f_t
    sta f_desx,y
    lda f_desx+1,y
    sbc f_t+1
    sta f_desx+1,y
fe_r
    rts
; A x K_EDGE (8): A the low byte, f_t+1 the high
fe_k
    sta f_t
    lda #0
    sta f_t+1
    lda f_t
    asl
    rol f_t+1
    asl
    rol f_t+1
    asl
    rol f_t+1
    rts
fe_far   .byte 152-EDGE, 0, 184-FIELD_Y-EDGE

; (A, f_t+1) x 2 ^ Y (Y > 0)
fs_shl
    asl
    rol f_t+1
    dey
    bne fs_shl
    rts

; f_desx + X += (A, f_t+1)
fs_add
    sta f_t
    lda f_t+1
; f_desx + X += (f_t, A)
fs_add16
    pha
    lda f_desx,x
    clc
    adc f_t
    sta f_desx,x
    pla
    adc f_desx+1,x
    sta f_desx+1,x
    rts

; f_desx + X /= 4 (signed, rounded toward 0: no drift either way)
fs_quarter
    lda f_desx+1,x
    bpl fq_s
    lda f_desx,x
    clc
    adc #3
    sta f_desx,x
    bcc fq_s
    inc f_desx+1,x
fq_s
    lda f_desx+1,x
    cmp #$80
    ror f_desx+1,x
    ror f_desx,x
    lda f_desx+1,x
    cmp #$80
    ror f_desx+1,x
    ror f_desx,x
    rts

; (f_t, A) / 2 (signed, rounded toward 0): A the low byte, f_t+1 the high
fs_half
    sta f_t+1
    bpl fh_s
    inc f_t
    bne fh_s
    inc f_t+1
fh_s
    lda f_t+1
    cmp #$80
    ror f_t+1
    ror f_t
    lda f_t
    rts

; ---------------------------------------------------------------------
; fl_moveall: every sheep moves, held by the field's edges and the pen's
; fences
fl_moveall
    ldx #NSHEEP-1
fm_l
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
    dex
    bpl fm_l
    jmp fl_census

; fl_census: a quarter of the flock a frame (CENSUS of them), so every 4
; frames: their alarms wear off (by 4), the pen's counted, and the middle
; of the flock still out found
CENSUS   = NSHEEP / 4
fl_census
    lda fl_tick
    and #3
    tay
    bne fc_go
    sta f_pen
    sta f_gsx
    sta f_gsx+1
    sta f_gsy
    sta f_gsy+1
fc_go
    lda fc_first,y
    tax
    clc
    adc #CENSUS
    sta f_t
fc_l
    lda fl_al,x
    sec
    sbc #4
    bcs fc_a
    lda #0
fc_a
    sta fl_al,x
    lda fl_stun,x      ; (and a stun, and a bark's order)
    beq fc_st
    dec fl_stun,x
fc_st
    lda fl_cmt,x
    beq fc_ct
    dec fl_cmt,x
fc_ct
    ; in the pen?
    lda #0
    sta fl_in,x
    lda fl_xh,x
    cmp #PEN_X0-4+1
    bcc fc_out
    cmp #PEN_X1-4
    bcs fc_out
    lda fl_yh,x
    cmp #PEN_Y0-4+1
    bcc fc_out
    cmp #PEN_Y1-4
    bcs fc_out
    inc fl_in,x
    inc f_pen
    bne fc_n
fc_out
    ; not: summed for the middle of those still out
    lda fl_xh,x
    clc
    adc f_gsx
    sta f_gsx
    bcc fc_g1
    inc f_gsx+1
fc_g1
    lda fl_yh,x
    clc
    adc f_gsy
    sta f_gsy
    bcc fc_n
    inc f_gsy+1
fc_n
    inx
    cpx f_t
    bne fc_l
    cpy #3
    bne fc_r
    ; the last quarter: the count, and the middle of those out (the sums /
    ; how many)
    lda f_pen
    sta fl_pen
    lda #NSHEEP
    sec
    sbc f_pen
    beq fc_r
    sta M_D
    lda #0
    sta M_CTRL
    sta M_N+2
    sta M_N+3
    sta M_D+1
    lda f_gsx
    sta M_N
    lda f_gsx+1
    sta M_N+1
    lda M_Q
    sta fl_gx
    lda f_gsy
    sta M_N
    lda f_gsy+1
    sta M_N+1
    lda M_Q
    sta fl_gy
fc_r
    rts
fc_first .byte 0, CENSUS, CENSUS*2, CENSUS*3

; mv_hold: X's move (from f_ox, f_oy; sheep 0-23, or the dog: X = DOG)
; stopped by the field's edges and the fences. Its velocity's turned back
; (and halved) on the axis it hit.
mv_hold
    ; the field's edges (x 0-152: a move left past 0 wraps to 255-; y)
    lda fl_xh,x
    cmp #153
    bcc mh_y
    lda f_ox
    sta fl_xh,x
    jsr mh_bx
mh_y
    lda fl_yh,x
    cmp #FIELD_Y
    bcc mh_yb
    cmp #185
    bcc mh_w
mh_yb
    lda f_oy
    sta fl_yh,x
    jsr mh_by
mh_w
    ; the fences: a middle that comes within 4 of one (and wasn't), over
    ; its length, goes back. Only near the pen (most of the time, nothing
    ; to do: a move's at most 2 pixels; nor if it's still on the same pixel)
    lda fl_xh,x
    cmp f_ox
    bne mh_w1
    lda fl_yh,x
    cmp f_oy
    beq mh_r0
mh_w1
    ; and only in a fence's band (well inside the pen, nothing either)
    lda fl_xh,x
    cmp #PEN_X0-8
    bcc mh_r0
    cmp #PEN_X1+1
    bcs mh_r0
    lda fl_yh,x
    cmp #PEN_Y0-8
    bcc mh_r0
    cmp #PEN_Y1+1
    bcs mh_r0
    lda fl_xh,x
    cmp #PEN_X0+1
    bcc mh_go
    cmp #PEN_X1-8
    bcs mh_go
    lda fl_yh,x
    cmp #PEN_Y0+1
    bcc mh_go
    cmp #PEN_Y1-8
    bcs mh_go
mh_r0
    rts
mh_go
    lda f_ox
    clc
    adc #4
    sta f_ox
    lda f_oy
    clc
    adc #4
    sta f_oy
    lda fl_xh,x
    clc
    adc #4
    sta f_nx
    lda fl_yh,x
    clc
    adc #4
    sta f_ny
    ; the left fence (but the gate): the middle now within 4 of it, and not
    ; before, over its length
    lda f_nx
    sec
    sbc #PEN_X0-4
    cmp #9
    bcs mh_right
    lda f_ox
    sec
    sbc #PEN_X0-4
    cmp #9
    bcc mh_right
    lda f_ny
    cmp #PEN_Y0-4
    bcc mh_right
    cmp #PEN_Y1+5
    bcs mh_right
    ldy fl_gate        ; (the gate shut: the whole fence)
    bne mh_bl
    cmp #GATE_Y0+4
    bcc mh_bl
    cmp #GATE_Y1-3
    bcc mh_right
mh_bl
    lda f_ox
    sec
    sbc #4
    sta fl_xh,x
    jsr mh_bx
mh_right
    ; the right fence, the same (no gate)
    lda f_nx
    sec
    sbc #PEN_X1-4
    cmp #9
    bcs mh_across
    lda f_ox
    sec
    sbc #PEN_X1-4
    cmp #9
    bcc mh_across
    lda f_ny
    cmp #PEN_Y0-4
    bcc mh_across
    cmp #PEN_Y1+5
    bcs mh_across
    lda f_ox
    sec
    sbc #4
    sta fl_xh,x
    jsr mh_bx
mh_across
    ; the top and bottom fences, between the left and right
    lda f_nx
    cmp #PEN_X0-4
    bcc mh_r1
    cmp #PEN_X1+5
    bcs mh_r1
    ldy #PEN_Y0
    jsr mh_ay
    ldy #PEN_Y1
; a fence across at y = Y
mh_ay
    sty f_t
    lda f_ny
    sec
    sbc f_t
    clc
    adc #4
    cmp #9
    bcs mh_r1
    lda f_oy
    sec
    sbc f_t
    clc
    adc #4
    cmp #9
    bcc mh_r1
    lda f_oy
    sec
    sbc #4
    sta fl_yh,x
    jmp mh_by
mh_r1
    rts
; the velocity turned back and halved: x, y
mh_bx
    lda fl_vxh,x
    eor #$FF
    sta f_t+1
    lda fl_vxl,x
    eor #$FF
    clc
    adc #1
    sta f_t
    lda f_t+1
    adc #0
    cmp #$80
    ror
    ror f_t
    sta fl_vxh,x
    lda f_t
    sta fl_vxl,x
    rts
mh_by
    lda fl_vyh,x
    eor #$FF
    sta f_t+1
    lda fl_vyl,x
    eor #$FF
    clc
    adc #1
    sta f_t
    lda f_t+1
    adc #0
    cmp #$80
    ror
    ror f_t
    sta fl_vyh,x
    lda f_t
    sta fl_vyl,x
    rts


; ---------------------------------------------------------------------
; dg_move: the dog runs where the stick says (crouched, slowly), barks
dg_move
    lda dg_bark
    beq dm_b
    dec dg_bark
dm_b
    lda dg_b1
    beq dm_reach
    lda #0
    sta dg_b1
    lda #BARK
    sta dg_bark
dm_reach
    ; its reach (the sheep's fear of it)
    lda #FEAR
    ldy dg_b2
    beq dm_r1
    lda #FEAR_LOW
dm_r1
    ldy dg_bark
    beq dm_r2
    lda #FEAR_BRK
dm_r2
    sta f_reach
    ; where it wants to go: the stick, at its speed (less each way
    ; diagonally)
    lda #0
    sta f_desx
    sta f_desx+1
    sta f_desy
    sta f_desy+1
    lda dg_joy
    and #$F0
    eor #$F0
    sta dg_push        ; 1 pushed: 7 right, 6 left, 5 down, 4 up
    ldy #0             ; Y: 0 straight, 2 diagonal
    and #$C0
    beq dm_s
    lda dg_push
    and #$30
    beq dm_s
    ldy #2
dm_s
    lda dg_b2
    beq dm_s2
    iny
    iny
    iny
    iny
dm_s2
    lda d_speed,y
    sta f_t
    lda d_speed+1,y
    sta f_vmax+1
    lda dg_push
    and #$80
    beq dm_l
    lda f_t
    sta f_desx
    lda f_vmax+1
    sta f_desx+1
    lda #0
    sta dg_left
dm_l
    lda dg_push
    and #$40
    beq dm_d
    ldx #0
    jsr dm_neg
    lda #2
    sta dg_left
dm_d
    lda dg_push
    and #$20
    beq dm_u
    lda f_t
    sta f_desy
    lda f_vmax+1
    sta f_desy+1
dm_u
    lda dg_push
    and #$10
    beq dm_v
    ldx #2
    jsr dm_neg
dm_v
    ; v += (want - v) / 2
    ldx #0
    ldy #0
    jsr dm_ease
    ldx #$40
    ldy #2
    jsr dm_ease
    ; the move
    ldx #DOG
    lda dg_xh
    sta f_ox
    lda dg_yh
    sta f_oy
    lda dg_xl
    clc
    adc dg_vxl
    sta dg_xl
    lda dg_xh
    adc dg_vxh
    sta dg_xh
    lda dg_yl
    clc
    adc dg_vyl
    sta dg_yl
    lda dg_yh
    adc dg_vyh
    sta dg_yh
    jsr mv_hold
    ; its frame: crouched, or its legs going while it runs
    lda dg_b2
    beq dm_run
    lda dg_left
    lsr
    ora #4
    sta dg_fr
    rts
dm_run
    lda dg_push
    beq dm_f
    inc dg_step
dm_f
    lda dg_step
    lsr
    lsr
    lsr
    and #1
    ora dg_left
    sta dg_fr
    rts
; the speed (f_t, f_vmax+1) the other way, into f_desx + X
dm_neg
    lda #0
    sec
    sbc f_t
    sta f_desx,x
    lda #0
    sbc f_vmax+1
    sta f_desx+1,x
    rts
; the dog's velocity, x (X 0, Y 0) or y (X $40, Y 2), eased halfway to
; f_desx + Y
dm_ease
    lda f_desx,y
    sec
    sbc dg_vxl,x
    sta f_e
    lda f_desx+1,y
    sbc dg_vxh,x
    cmp #$80
    ror
    ror f_e
    sta f_e+1
    lda dg_vxl,x
    clc
    adc f_e
    sta dg_vxl,x
    lda dg_vxh,x
    adc f_e+1
    sta dg_vxh,x
    rts
d_speed .word D_RUN, D_DIAG, D_SLOW, D_SLOWD

; ---------------------------------------------------------------------
; fl_hud: the status line (hud, 20 characters: doublewide, a character's
; code its glyph x 2, sheepdog.bas's alphachars from ' '): "PEN nn/24",
; and the time, "mm:ss"
hud      = $6300
hd_min   = $6214
hd_sec   = $6215
G_0      = (48-32)*2  ; '0'
fl_hud
    ldx #19
    lda #0
hh_c
    sta hud,x
    dex
    bpl hh_c
    ldx #0
hh_t
    lda hh_text,x
    beq hh_n
    sec
    sbc #32            ; ' '
    asl
    sta hud,x
    inx
    bne hh_t
hh_n
    lda fl_pen
    ldx #4
    jsr hh_two
    lda hd_min
    ldx #15
    jsr hh_two
    lda #(58-32)*2     ; ':'
    sta hud+17
    lda hd_sec
    ldx #18
; A (0-99) as two digits at hud + X
hh_two
    ldy #G_0
hh_10
    cmp #10
    bcc hh_1
    sbc #10
    iny
    iny
    bne hh_10
hh_1
    pha
    tya
    sta hud,x
    pla
    asl
    adc #G_0
    sta hud+1,x
    rts
hh_text .byte "PEN   /24", 0

; ---------------------------------------------------------------------
; fl_plot: the flock into the display lists (instead of plotsprite: 4-byte
; headers, and only the zones a sheep's in: it's 8 lines in a 16-line
; zone, so it reaches the next zone only from line 9 of its own). As
; 7800basic's plotsprite: a sprite at line k of zone z is drawn from its
; graphics' high byte | k in z, and that - 16 in z + 1 (its pages count
; down, and the DMA holes above and below are blank)
fp_i     = $6250
fp_lo    = $6251
fp_hi    = $6252
fp_x     = $6253
fp_y     = $6254
fp_pw    = $6255
fp_st    = $6257  ; the first plotted, a different one each frame
fp_k     = $6258
SHEEP_PW = (1 << 5) | sheep0_width_twoscompliment   ; palette 1
RAM_PW   = (4 << 5) | sheep0_width_twoscompliment   ; a ram: palette 4,
fl_plot                                               ; ram0-3 after sheep3
    ; (in turn from fp_st, 5 on each frame: a zone too full for MARIA's
    ; time on a line loses the last few, so they flicker, not vanish)
    lda fp_st
    clc
    adc #5
    cmp #NSHEEP
    bcc fp_st1
    sbc #NSHEEP
fp_st1
    sta fp_st
    tax
    lda #NSHEEP
    sta fp_k
fp_l
    stx fp_i
    lda fl_stun,x      ; stunned: it blinks
    beq fp_v
    lda fl_tick
    and #4
    bne fp_n
fp_v
    lda #SHEEP_PW
    sta fp_pw
    lda fl_fr,x
    cpx #2
    bcs fp_s
    tay
    lda fl_haz
    and #HZ_RAMS
    beq fp_s0
    lda #RAM_PW
    sta fp_pw
    tya
    ora #4
    bne fp_s
fp_s0
    tya
fp_s
    asl
    clc
    adc #<sheep0
    sta fp_lo
    lda fl_xh,x
    sta fp_x
    lda fl_yh,x
    sta fp_y
    lsr
    lsr
    lsr
    lsr
    tax
    lda fp_y
    and #15
    ora #>sheep0
    jsr fp_put
    lda fp_y
    and #15
    cmp #9
    bcc fp_n
    ora #>sheep0
    sec
    sbc #16
    inx
    cpx #WZONECOUNT
    bcs fp_n
    jsr fp_put
fp_n
    ldx fp_i
    dex
    bpl fp_n2
    ldx #NSHEEP-1
fp_n2
    dec fp_k
    bne fp_l
    rts
; a header (fp_lo, A, fp_x) at the end of zone X's display list (if there's
; room)
fp_put
    sta fp_hi
    lda DLPOINTL,x
    clc
    adc doublebufferdloffset
    sta dlpnt
    lda DLPOINTH,x
    adc #0
    sta dlpnt+1
    ldy dlend,x
    cpy #DLLASTOBJ
    bcs fp_r
    lda fp_lo
    sta (dlpnt),y
    iny
    lda fp_pw
    sta (dlpnt),y
    iny
    lda fp_hi
    sta (dlpnt),y
    iny
    lda fp_x
    sta (dlpnt),y
    iny
    tya
    sta dlend,x
fp_r
    rts

; fl_plotx: the dog, and the hazards about, as fl_plot does the flock
; (dog0, hiker0, wolf0, crow0: each in its palette; the hiker's 12 lines
; tall, so it reaches the next zone sooner)
px_lo    .byte <dog0, <hiker0, <wolf0, <crow0
px_hi    .byte >dog0, >hiker0, >wolf0, >crow0
px_pw    .byte (2 << 5) | dog0_width_twoscompliment, (6 << 5) | hiker0_width_twoscompliment
         .byte (5 << 5) | wolf0_width_twoscompliment, (7 << 5) | crow0_width_twoscompliment
px_nx    .byte 17-8, 17-12, 17-8, 17-8   ; from this line of its zone, into the next
fl_plotx
    ldy #0
px_l
    sty fp_k
    tya
    beq px_on          ; (the dog's always out)
    lda hz_st-1,y
    beq px_n
px_on
    lda px_pw,y
    sta fp_pw
    lda dg_fr          ; its frame: the dog's own, the others' in the arrays
    cpy #0
    beq px_f
    tya
    clc
    adc #DOG
    tax
    lda fl_fr,x
px_f
    asl
    clc
    adc px_lo,y
    sta fp_lo
    tya
    clc
    adc #DOG
    tax
    lda fl_xh,x
    sta fp_x
    lda fl_yh,x
    sta fp_y
    lsr
    lsr
    lsr
    lsr
    tax
    lda fp_y
    and #15
    ora px_hi,y
    jsr fp_put
    ldy fp_k
    lda fp_y
    and #15
    cmp px_nx,y
    bcc px_n
    ora px_hi,y
    sec
    sbc #16
    inx
    cpx #WZONECOUNT
    bcs px_n
    jsr fp_put
px_n
    ldy fp_k
    iny
    cpy #4
    bne px_l
    rts

; fl_title: the title's two lines for field A (0 to NFIELDS-1, save.asm):
; hud "< n NAME >", and hud+20 its best time, "BEST mm:ss" (blank if none)
fl_title
    sta f_i
    ldx #39
    lda #0
ft_c
    sta hud,x
    dex
    bpl ft_c
    lda f_i            ; its name: ft_names + 20 x A
    asl
    asl
    sta f_t
    asl
    asl
    clc
    adc f_t
    tay
    ldx #0
ft_n
    lda ft_names,y
    sec
    sbc #32            ; ' '
    asl
    sta hud,x
    iny
    inx
    cpx #20
    bne ft_n
    ldy f_i
    lda sv_min,y
    cmp #$FF
    beq ft_r
    ldx #3
ft_b
    lda hb_text,x
    sec
    sbc #32
    asl
    sta hud+25,x
    dex
    bpl ft_b
    lda #(58-32)*2     ; ':'
    sta hud+32
    lda sv_sec,y
    pha
    lda sv_min,y
    ldx #30
    jsr hh_two
    pla
    ldx #33
    jmp hh_two
ft_r
    rts
hb_text .byte "BEST"
ft_names
    .byte "    < 1 MEADOW >    "
    .byte "   < 2 FOOTPATH >   "
    .byte "   < 3 HILLSIDE >   "
    .byte "     < 4 MOOR >     "
    .byte "    < 5 STORM >     "
