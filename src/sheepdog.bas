 rem ** Sheepdog 7800
 rem ** A border collie herding a flock into its pen. Every sheep follows
 rem ** the flocking rules each frame (asm/flock.asm): stay near the
 rem ** others, go their way, keep apart, run from the dog. See
 rem ** docs/DESIGN.md. Needs the AstroCart math unit and its trig block
 rem ** ($0420-$043F, docs/MATHUNIT.md).
 rem **
 rem ** The title (the flock grazing, the dog lying by), then the field:
 rem ** pen all 24, against the clock. The gate shuts behind the last one;
 rem ** the time's best kept. At LIMIT minutes the clock stops: time's up.
 rem ** The music (asm/sound.asm, tools/music.py: two POKEYs, or one) lives
 rem ** in bank 7: the theme, the field (its voices open as the pen
 rem ** fills), all penned, time's up.

 rem ** 128K SuperGame with 16K of RAM at $4000: the display lists in
 rem ** $4000-$5FFF (room for a flock bunched in a zone), the flock's in
 rem ** $6000 on (asm/flock.asm), the music's at $7100. Bank 1 starts the
 rem ** program: it goes straight to bank 8, fixed at $C000, which has all
 rem ** the code and the graphics. Bank 7: the music and its player (the
 rem ** NMI switches it in to play a frame, and back).
 set romsize 128kRAM
 set zoneheight 16
 set screenheight 192
 set doublewide on
 set dlmemory $4000 $5FFF
 displaymode 160A

 rem ** the clock stops (time's up) at LIMIT minutes
 const LIMIT = 5

 characterset font
 alphachars ' !~#$%&~()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefgh'

 goto start

 rem =====================================================================
 rem ** Bank 7: the music and its player (asm/sound.asm, gen/music.asm)
 rem =====================================================================
 bank 7
 inline sound.asm
 inline music.asm
 inline sfx.asm

 bank 8
 inline flock.asm
 inline game.asm

start
 dim tmp = a
 dim frm = b
 dim gstate = c
 dim fireheld = d
 dim resetheld = e
 dim bestm = f
 dim bests = g
 dim barkv = h
 dim besthas = i
 dim stage = j

 rem ** asm/flock.asm's RAM
 dim dgx = $6038
 dim dgy = $6078
 dim dgf = $6208
 dim dgjoy = $6209
 dim dgb1 = $620A
 dim dgb2 = $620B
 dim penned = $6210
 dim mins = $6214
 dim secs = $6215
 dim gate = $6219
 dim hud = $6300
 dim lastt = $6218
 dim markb = $6401
 dim markc = $6402
 dim markd = $6403
 dim marke = $6404
 dim markf = $6405
 rem ** asm/sound.asm's: the voice mask and the key, from the next bar line
 dim musmask = $7186
 dim mustrans = $7185

 rem ** The math unit ($043F reads $A1) and its trig block ($042F, $A2)
 asm
 lda $043F
 sta tmp
end
 if tmp <> $A1 then goto nomath
 asm
 lda $042F
 sta tmp
end
 if tmp <> $A2 then goto nomath

 rem ** the field green; P0 text (white), P1 sheep (wool, face, shadow),
 rem ** P2 the dog (black, white, tongue), P3 the fence (wood, its shadow,
 rem ** the posts), P4 the title (gold)
 BACKGRND = $C4
 P0C1 = $0F
 P1C1 = $0F : P1C2 = $00 : P1C3 = $08
 P2C1 = $00 : P2C2 = $0F : P2C3 = $34
 P3C1 = $F8 : P3C2 = $F3 : P3C3 = $F5
 P4C1 = $1C
 besthas = 0
 asm
 jsr mus_boot
end

 rem =====================================================================
 rem ** The title: the flock grazing, the dog lying by; fire (or reset)
 rem ** starts
 rem =====================================================================
title
 asm
 lda #56
 jsr fl_init_at
end
 gstate = 0 : frm = 0
 doublebuffer off
 clearscreen
 plotchars 'S H E E P D O G' 4 20 1
 plotchars 'HERD THEM HOME' 0 24 3
 if besthas then gosub besttext : plotchars hud 0 0 11 20
 drawscreen
 doublebuffer on
 savescreen
 musmask = $3F : mustrans = 0
 asm
 lda #MUS_TITLE
 jsr mus_call
end
 goto main

 rem =====================================================================
 rem ** A new game: the flock and the dog put out, the clock at 0
 rem =====================================================================
newgame
 asm
 jsr fl_init
end
 gstate = 1 : frm = 0 : secs = 0 : mins = 0 : stage = 255
 gosub fieldscreen
 goto main

 rem ** the field's screen: the pen (chars 12-17, rows 3-8; its gate rows
 rem ** 5-6 on the left, open or shut)
fieldscreen
 doublebuffer off
 clearscreen
 plotchars 'daaaae' 3 96 3
 plotchars 'c    c' 3 96 4
 if gate then plotchars 'c    c' 3 96 5 : plotchars 'c    c' 3 96 6 : goto fieldscreen2
 plotchars '     c' 3 96 5
 plotchars '     c' 3 96 6
fieldscreen2
 plotchars 'c    c' 3 96 7
 plotchars 'faaaag' 3 96 8
 drawscreen
 doublebuffer on
 savescreen
 return

main
 rem ** (the RIOT timer, 1024 cycles a tick, from here: asm/flock.asm
 rem ** steers fewer sheep after a frame that ran long; markb-markf time
 rem ** the sections, tools/emu/flocktest.lua)
 asm
 lda #255
 sta $0297
end
 restorescreen
 markb = INTIM
 rem ** the stick and the buttons: the dog's, but on the title (lying by)
 rem ** (7800basic's joy0fire1 is button 1, joy0fire0 button 2)
 tmp = 0
 if joy0fire1 then tmp = 1
 if gstate = 0 then dgjoy = $F0 : dgb2 = 1 : goto input2
 dgjoy = SWCHA
 dgb2 = 0
 if joy0fire0 then dgb2 = 1
input2
 if !tmp || fireheld then goto input3
 if gstate = 0 then fireheld = 1 : goto newgame
 if gstate = 1 then dgb1 = 1 : barkv = 15
 if gstate > 1 then fireheld = 1 : goto title
input3
 fireheld = tmp
 markc = INTIM
 asm
 jsr fl_frame
end
 markd = INTIM
 asm
 jsr fl_plot
end
 plotsprite dog0 2 dgx dgy dgf
 marke = INTIM

 frm = frm + 1
 if gstate = 0 then goto titleframe
 rem ** the count and the time
 asm
 jsr fl_hud
end
 plotchars hud 0 0 0 20
 if gstate = 2 then plotchars 'ALL PENNED!' 4 36 11
 if gstate = 3 then plotchars 'TIME UP!' 4 48 11

 rem ** a bark: a falling yelp on the TIA
 AUDV0 = 0
 if barkv then barkv = barkv - 1 : AUDC0 = 7 : tmp = 4 + barkv / 2 : AUDF0 = tmp : AUDV0 = 8

 if gstate <> 1 then goto clock
 rem ** all penned: the gate shuts, the clock stops
 if penned = 24 then goto allin
 tmp = frm & 7
 if !tmp then gosub fieldmusic
 if frm < 60 then goto clock
 frm = 0
 secs = secs + 1
 if secs = 60 then secs = 0 : mins = mins + 1
 if mins = LIMIT then goto timeup
 goto clock

titleframe
 tmp = frm & 32
 if tmp then plotchars 'PRESS FIRE' 0 40 9

clock
 markf = INTIM
 lastt = INTIM
 doublebuffer flip
 if !switchreset then resetheld = 0 : goto main
 if resetheld then goto main
 resetheld = 1
 goto newgame

allin
 gate = 1 : gstate = 2
 gosub fieldscreen
 rem ** the best time
 if !besthas then goto newbest
 if mins < bestm then goto newbest
 if mins > bestm then goto allin2
 if secs >= bests then goto allin2
newbest
 bestm = mins : bests = secs : besthas = 1
allin2
 musmask = $3F : mustrans = 0
 asm
 lda #MUS_WON
 jsr mus_call
end
 goto clock

timeup
 gstate = 3
 musmask = $3F : mustrans = 0
 asm
 lda #MUS_OVER
 jsr mus_call
end
 goto clock

 rem ** the field's music: its voices open as the pen fills (a stage
 rem ** every 5 sheep: fieldmask), and it lifts a tone for the last few
 rem ** (fieldkey). They change at the next bar line (asm/sound.asm).
 rem ** Voices: 1 lead, 2 bass, 4 harmony, 8 pad, 16 drums, 32 hats.
fieldmusic
 tmp = penned / 5
 if tmp = stage then return
 stage = tmp
 musmask = fieldmask[tmp] : mustrans = fieldkey[tmp]
 asm
 lda #MUS_FIELD
 jsr mus_call
end
 return

 rem ** the best time into the status line's text: "BEST mm:ss"
besttext
 asm
 lda bestm
 ldx bests
 jsr fl_best
end
 return

 rem ** none penned: bass and hats (a trot); then the drums, the pad, the
 rem ** harmony; the lead for the last few (one POKEY: bass, then bass and
 rem ** drums, then the lead too)
 data fieldmask
 $22, $32, $3A, $3E, $3F
end
 data fieldkey
 0, 0, 0, 0, 2
end

nomath
 clearscreen
 plotchars 'NEEDS THE ASTROCART' 0 4 5
 plotchars 'MATH UNIT (V2)' 0 24 7
 drawscreen
nomathloop
 drawscreen
 goto nomathloop

 rem ** the NMI: a frame of the music (bank 7 in, and back)
userinterrupt
 asm
 lda currentbank
 pha
 lda #MUSIC_BANK
 sta $8000
 jsr snd_tick
 pla
 sta $8000
 rts
end

 rem ** the graphics (tools/gfx.py)
 incgraphic gfx/font.png 160A 0 1 2 3
 incgraphic gfx/sheep0.png 160A 0 1 2 3
 incgraphic gfx/sheep1.png 160A 0 1 2 3
 incgraphic gfx/sheep2.png 160A 0 1 2 3
 incgraphic gfx/sheep3.png 160A 0 1 2 3
 incgraphic gfx/dog0.png 160A 0 1 2 3
 incgraphic gfx/dog1.png 160A 0 1 2 3
 incgraphic gfx/dog2.png 160A 0 1 2 3
 incgraphic gfx/dog3.png 160A 0 1 2 3
 incgraphic gfx/dog4.png 160A 0 1 2 3
 incgraphic gfx/dog5.png 160A 0 1 2 3
