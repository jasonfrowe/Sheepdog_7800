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
 inline hazard.asm
 inline savekey.asm
 inline save.asm

start
 dim tmp = a
 dim frm = b
 dim gstate = c
 dim fireheld = d
 dim resetheld = e
 dim field = f
 dim stickheld = g
 dim spare = h
 dim stick = i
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
 dim hzev = $6285
 rem ** asm/hazard.asm's: the hiker, the wolf and the crow (their states:
 rem ** 0 away), in the flock's arrays after the dog
 dim hkst = $6270
 dim wfst = $6271
 dim crst = $6272
 dim hkx = $6039
 dim hky = $6079
 dim hkf = $6119
 dim wfx = $603A
 dim wfy = $607A
 dim wff = $611A
 dim crx = $603B
 dim cry = $607B
 dim crf = $611B
 dim hud = $6300
 dim hud2 = $6314
 rem ** asm/save.asm's: the best times, a field each ($FF minutes: none)
 dim bestmin = $6430
 dim bestsec = $6438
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
 P4C1 = $1C : P4C2 = $00 : P4C3 = $26
 rem ** P4 is the rams' too (horns, face, tan wool); P5 the wolf (grey,
 rem ** dark, pale), P6 the hiker (red, skin, jeans), P7 the crow
 P5C1 = $06 : P5C2 = $02 : P5C3 = $0A
 P6C1 = $44 : P6C2 = $3C : P6C3 = $84
 P7C1 = $00 : P7C2 = $08 : P7C3 = $1C
 field = 0
 asm
 jsr mus_boot
 jsr sv_load
end

 rem =====================================================================
 rem ** The title: the flock grazing, the dog lying by; fire (or reset)
 rem ** starts
 rem =====================================================================
title
 asm
 lda #56
 jsr fl_init_at
 jsr hz_off
end
 gstate = 0 : frm = 0
 gosub titlescreen
 musmask = $3F : mustrans = 0
 asm
 lda #MUS_TITLE
 jsr mus_call
end
 goto main

 rem ** the title's screen: the name, the field chosen (the stick picks
 rem ** it) and its best time, in its colours
titlescreen
 BACKGRND = fieldbg[field]
 doublebuffer off
 clearscreen
 plotchars 'S H E E P D O G' 4 20 1
 plotchars 'HERD THEM HOME' 0 24 3
 asm
 lda field
 jsr fl_title
end
 plotchars hud 0 0 10 20
 plotchars hud2 0 0 11 20
 drawscreen
 doublebuffer on
 savescreen
 return

 rem =====================================================================
 rem ** A new game: the flock and the dog put out, the clock at 0
 rem =====================================================================
newgame
 asm
 jsr fl_init
 lda field
 jsr hz_init
end
 BACKGRND = fieldbg[field]
 gstate = 1 : frm = 0 : secs = 0 : mins = 0 : stage = 255
 gosub fieldscreen
 goto main

 rem ** the field's screen: the pen (chars 12-17, rows 3-8; its gate rows
 rem ** 5-6 on the left, open or shut)
fieldscreen
 doublebuffer off
 clearscreen
 rem ** (the uprights one character each: blanks between would cost DMA)
 plotchars 'daaaae' 3 96 3
 plotchars 'c' 3 96 4 : plotchars 'c' 3 136 4
 plotchars 'c' 3 136 5
 plotchars 'c' 3 136 6
 if gate then plotchars 'c' 3 96 5 : plotchars 'c' 3 96 6
 plotchars 'c' 3 96 7 : plotchars 'c' 3 136 7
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
 if gstate > 0 then goto input1
 rem ** the title: left and right pick the field
 dgjoy = $F0 : dgb2 = 1
 stick = 0
 if joy0left then stick = 255
 if joy0right then stick = 1
 if !stick then stickheld = 0 : goto input2
 if stickheld then goto input2
 stickheld = 1
 field = field + stick
 if field = 255 then field = 4
 if field = 5 then field = 0
 gosub titlescreen
 goto clock
input1
 dgjoy = SWCHA
 dgb2 = 0
 if joy0fire0 then dgb2 = 1
input2
 if !tmp || fireheld then goto input3
 if gstate = 0 then fireheld = 1 : goto newgame
 if gstate = 1 then dgb1 = 1 : gosub barksound
 if gstate > 1 then fireheld = 1 : goto title
input3
 fireheld = tmp
 markc = INTIM
 asm
 jsr fl_frame
end
 markd = INTIM
 rem ** the dog and the hazards first: a zone with too many in it for
 rem ** MARIA's time on a line loses the last ones, and those are sheep
 rem ** (a few different ones each frame: asm/flock.asm's fl_plot)
 plotsprite dog0 2 dgx dgy dgf
 if hkst then plotsprite hiker0 6 hkx hky hkf
 if wfst then plotsprite wolf0 5 wfx wfy wff
 if crst then plotsprite crow0 7 crx cry crf
 asm
 jsr fl_plot
end
 marke = INTIM

 frm = frm + 1
 if gstate = 0 then goto titleframe
 rem ** the count and the time
 asm
 jsr fl_hud
end
 plotchars hud 0 0 0 20
 if gstate = 2 then plotchars 'ALL PENNED!' 4 8 11
 if gstate = 3 then plotchars 'TIME UP!' 4 20 11

 rem ** a hazard's call (asm/hazard.asm)
 if hzev then tmp = hzev : hzev = 0 : gosub sound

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
 asm
 lda #SFX_GATE
 jsr sfx_call
end
 rem ** the field's best time: kept, and saved (asm/save.asm)
 tmp = bestmin[field]
 if tmp = 255 then goto newbest
 if mins < tmp then goto newbest
 if mins > tmp then goto allin2
 tmp = bestsec[field]
 if secs >= tmp then goto allin2
newbest
 bestmin[field] = mins : bestsec[field] = secs
 asm
 jsr sv_save
end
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
 lda field
 clc
 adc #MUS_FIELD
 jsr mus_call
end
 return

 rem ** effect tmp (gen/sfx.asm's SFX_*), on the TIA; the bark. (In
 rem ** 7800basic an asm symbol is an address: SFX_* are loaded in asm.)
sound
 asm
 lda tmp
 jsr sfx_call
end
 return
barksound
 asm
 lda #SFX_BARK
 jsr sfx_call
end
 return

 rem ** the fields' colours: 1 meadow, 2 footpath, 3 hillside, 4 moor,
 rem ** 5 storm
 data fieldbg
 $C4, $D4, $B4, $E4, $A2
end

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
 incgraphic gfx/ram0.png 160A 0 1 2 3
 incgraphic gfx/ram1.png 160A 0 1 2 3
 incgraphic gfx/ram2.png 160A 0 1 2 3
 incgraphic gfx/ram3.png 160A 0 1 2 3
 incgraphic gfx/dog0.png 160A 0 1 2 3
 incgraphic gfx/dog1.png 160A 0 1 2 3
 incgraphic gfx/dog2.png 160A 0 1 2 3
 incgraphic gfx/dog3.png 160A 0 1 2 3
 incgraphic gfx/dog4.png 160A 0 1 2 3
 incgraphic gfx/dog5.png 160A 0 1 2 3
 incgraphic gfx/wolf0.png 160A 0 1 2 3
 incgraphic gfx/wolf1.png 160A 0 1 2 3
 incgraphic gfx/wolf2.png 160A 0 1 2 3
 incgraphic gfx/wolf3.png 160A 0 1 2 3
 incgraphic gfx/crow0.png 160A 0 1 2 3
 incgraphic gfx/crow1.png 160A 0 1 2 3
 incgraphic gfx/crow2.png 160A 0 1 2 3
 incgraphic gfx/crow3.png 160A 0 1 2 3
 incgraphic gfx/hiker0.png 160A 0 1 2 3
 incgraphic gfx/hiker1.png 160A 0 1 2 3
 incgraphic gfx/hiker2.png 160A 0 1 2 3
 incgraphic gfx/hiker3.png 160A 0 1 2 3
 incgraphic gfx/hiker4.png 160A 0 1 2 3
