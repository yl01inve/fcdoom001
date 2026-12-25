; FCDOOM001 - DOOM E1M1 recreation for NROM-256 (mapper 0).
; Copyright (C) 2026 fcdoom001 team (deepseek + glm + muse). GPL-3.0-only.
; Free-movement first-person raycaster. No mapper, no extra chips, no cart RAM.
.macpack longbranch
.include "charmap.inc"

BTN_A=$80
BTN_B=$40
BTN_SEL=$20
BTN_START=$10
BTN_UP=$08
BTN_DOWN=$04
BTN_LEFT=$02
BTN_RIGHT=$01

MT_SGT=9
MT_IMP=185
MT_ZOM=188
MAP_W=72
MAP_H=45
VIEW_H=24
SPEED=96
TURN=3
MON_SPEED=24
MON_RANGE=12
MON_ATK=2
CPU_TURN=32
K_WALL=VIEW_H*384

.segment "HEADER"
  .byte $4E,$45,$53,$1A, 2, 1, $00, $00
.segment "CHARS"
  .incbin "chr.bin"

.segment "ZEROPAGE"
frame:      .res 1
nmi_ready:  .res 1
ppumask_v:  .res 1
ppuctrl_v:  .res 1
ptr:        .res 2
tmp:        .res 10
pad:        .res 2
padprev:    .res 2
padnew:     .res 2
posx:       .res 2
posy:       .res 2
dir:        .res 1
colc:       .res 1
rdx:        .res 2
rdy:        .res 2
mapx:       .res 1
mapy:       .res 1
stepx:      .res 1
stepy:      .res 1
diff:       .res 1
ddx:        .res 2
ddy:        .res 2
sdx:        .res 2
sdy:        .res 2
side:       .res 1
wdist:      .res 2
wtop:       .res 1
wbot:       .res 1
mul:        .res 4
health:     .res 1
armor:      .res 1
ammo:       .res 1
weapon:     .res 1
spd:        .res 1
mcx:        .res 2
mcy:        .res 2
mfwd:       .res 2
mrt:        .res 2
mcol:       .res 1
mhgt:       .res 1
mang:       .res 1
mi:         .res 1
mnum:       .res 1
mprox:      .res 1
mmx:        .res 2
mmy:        .res 2
mcell:      .res 1
mcell2:     .res 1
wcool:      .res 1
mtarget:    .res 1
mbest:      .res 1
cpu:        .res 1
cpi:        .res 1
win:        .res 1
wtimer:     .res 1

.segment "BSS"
fb:         .res VIEW_H*32
vbuf:       .res 128
zbuf:       .res 32
mx:         .res 58
my:         .res 58
mtype:      .res 29
mstate:     .res 29
mhp:        .res 29
mtimer:     .res 29
ipick:      .res 10

.segment "CODE"
reset:
  sei
  cld
  ldx #$40
  stx $4017
  ldx #$FF
  txs
  inx
  stx $2000
  stx $2001
  stx $4010
  bit $2002
: bit $2002
  bpl :-
  lda #0
  ldx #0
: sta $000,x
  sta $0100,x
  sta $0300,x
  sta $0400,x
  sta $0500,x
  sta $0600,x
  sta $0700,x
  inx
  bne :-
  bit $2002
  lda #%10010000
  sta ppuctrl_v
  jsr clear_oam
  jsr load_palettes
  jsr draw_hud
  lda #<7296
  sta posx
  lda #>7296
  sta posx+1
  lda #<4992
  sta posy
  lda #>4992
  sta posy+1
  lda #64
  sta dir
  lda #100
  sta health
  lda #0
  sta armor
  sta weapon
  lda #50
  sta ammo
  lda #0
  sta wcool
  jsr init_monsters
  lda #%00011110
  sta ppumask_v
  sta $2001
  lda ppuctrl_v
  sta $2000

main_loop:
: lda nmi_ready
  bne :-
  lda win
  bne @cleared
  lda health
  bne :+
  jmp reset
:
  jsr read_pads
  jsr cpu_toggle
  lda cpu
  beq @human
  jsr cpu_control
  jsr cpu_fire
  jmp @moved
@human:
  jsr move_player
  jsr player_fire
@moved:
  jsr mon_update
  jsr render
  jsr draw_monsters
  jsr blit
  lda #1
  sta nmi_ready
  jmp main_loop
@cleared:
  lda wtimer
  bne @dec
  jsr draw_win
  lda #30
  sta wtimer
  jmp @keep
@dec:
  dec wtimer
  bne @keep
  jmp reset
@keep:
  lda #1
  sta nmi_ready
  jmp main_loop

; SELECT toggles CPU auto-play
cpu_toggle:
  lda pad
  and #BTN_SEL
  beq @off
  lda padprev
  and #BTN_SEL
  beq @press
  rts
@press:
  lda cpu
  eor #1
  sta cpu
  bne @reset_route
  rts
@reset_route:
  lda #0
  sta cpi
@off:
  rts

nmi:
  pha
  txa
  pha
  tya
  pha
  lda nmi_ready
  beq @d
  lda #0
  sta $2003
  lda #>$0200
  sta $4014
  lda #0
  sta $2005
  sta $2005
  lda ppuctrl_v
  sta $2000
  lda ppumask_v
  sta $2001
  lda #0
  sta nmi_ready
@d:
  inc frame
  pla
  tay
  pla
  tax
  pla
irq:
  rti

clear_oam:
  lda #$F8
  ldx #0
: sta $0200,x
  inx
  bne :-
  rts

read_pads:
  lda pad
  sta padprev
  lda pad+1
  sta padprev+1
@again:
  jsr strobe
  lda pad
  sta tmp
  lda pad+1
  sta tmp+1
  jsr strobe
  lda pad
  cmp tmp
  bne @again
  lda pad+1
  cmp tmp+1
  bne @again
  rts
strobe:
  lda #1
  sta $4016
  sta pad+1
  lsr a
  sta $4016
: lda $4016
  and #3
  cmp #1
  rol pad
  lda $4017
  and #3
  cmp #1
  rol pad+1
  bcc :-
  rts

; ------------------------------------------------------------ movement
move_player:
  lda pad
  and #BTN_LEFT
  beq :+
  lda dir
  sec
  sbc #TURN
  sta dir
: lda pad
  and #BTN_RIGHT
  beq :+
  lda dir
  clc
  adc #TURN
  sta dir
: lda pad
  and #BTN_UP
  beq :+
  lda #SPEED
  jsr walk
: lda pad
  and #BTN_DOWN
  beq :+
  lda #SPEED
  eor #$FF
  clc
  adc #1
  jsr walk
: rts

; ------------------------------------------------------------ CPU auto-play
; Follows the build-time BFS waypoint list (cpu_path) from the start cell to
; E1M1's exit; each step is a cardinal cell move, so it turns to the required
; heading then walks. Reaching the last waypoint sets win.
cpu_control:
  lda cpi
  cmp #cpu_path_len
  bcs @reached
  asl a
  tay
  lda cpu_path,y
  sta tmp+3                        ; target col
  lda cpu_path+1,y
  sta tmp+4                        ; target row
  lda posx+1
  cmp tmp+3
  bne @move
  lda posy+1
  cmp tmp+4
  bne @move
  inc cpi                          ; arrived at this waypoint
  rts
@move:
  lda posx+1
  cmp tmp+3
  bcc @east
  bne @west
  lda posy+1
  cmp tmp+4
  bcc @north
  lda #192                         ; south
  jmp @got
@north:
  lda #64
  jmp @got
@east:
  lda #0
  jmp @got
@west:
  lda #128
@got:
  sta tmp+5                        ; desired heading
  sec
  sbc dir
  beq @walk                        ; already facing it
  cmp #128
  bcs @right
  cmp #CPU_TURN                    ; turn left by min(CPU_TURN,diff)
  bcc :+
  lda #CPU_TURN
: clc
  adc dir
  sta dir
  rts
@right:
  eor #$FF
  clc
  adc #1                           ; neg = 256 - diff
  cmp #CPU_TURN
  bcc :+
  lda #CPU_TURN
: sta tmp+6
  lda dir
  sec
  sbc tmp+6
  sta dir
  rts
@walk:
  lda #SPEED
  jsr walk
  rts
@reached:
  lda #1
  sta win
  rts

; fire only when a live monster is near the crosshair (saves ammo, aims)
cpu_fire:
  lda wcool
  beq @go
  rts
@go:
  lda ammo
  beq @done
  lda #0
  sta mi
@scan:
  lda mi
  cmp mnum
  bcs @done
  tax
  lda mstate,x
  beq @next
  jsr calc_mon
  bcc @next
  lda mcol
  sec
  sbc #16
  bpl @abs
  eor #$FF
  clc
  adc #1
@abs:
  cmp #3
  bcc @fire
@next:
  inc mi
  jmp @scan
@fire:
  lda #BTN_A
  sta pad
  jsr player_fire
@done:
  rts

; walk: A = signed speed; move along dir, x then y, with cell collision
walk:
  sta spd
  sta tmp+8                      ; speed for mulspeed (X used a stale value before)
  ldx dir
  lda cos_lo,x
  sta tmp+2
  lda cos_hi,x
  sta tmp+3
  jsr mulspeed
  clc
  lda posx
  adc tmp+0
  sta mcx
  lda posx+1
  adc tmp+1
  sta mcy
  lda mcy
  sta tmp+6
  lda posy+1
  sta tmp+7
  jsr probe
  bne @skipx
  lda mcx
  sta posx
  lda mcy
  sta posx+1
@skipx:
  lda spd
  sta tmp+8
  ldx dir
  lda sin_lo,x
  sta tmp+2
  lda sin_hi,x
  sta tmp+3
  jsr mulspeed
  clc
  lda posy
  adc tmp+0
  sta mcx
  lda posy+1
  adc tmp+1
  sta mcy
  lda posx+1
  sta tmp+6
  lda mcy
  sta tmp+7
  jsr probe
  bne @skipy
  lda mcx
  sta posy
  lda mcy
  sta posy+1
@skipy:
  rts

; probe: cell (col=tmp+6, row=tmp+7) -> A = 0 open / 1 solid
probe:
  lda tmp+6
  cmp #MAP_W
  bcs @solid
  lda tmp+7
  cmp #MAP_H
  bcs @solid
  lda tmp+7
  asl a
  tay
  lda rowbase,y
  sta tmp+8
  lda rowbase+1,y
  sta tmp+9
  clc
  lda tmp+8
  adc tmp+6
  sta tmp+8
  lda tmp+9
  adc #0
  sta tmp+9
  clc
  lda #<map_walls
  adc tmp+8
  sta ptr
  lda #>map_walls
  adc tmp+9
  sta ptr+1
  ldy #0
  lda (ptr),y
  rts
@solid:
  lda #1
  rts

; mulspeed: (tmp+2/tmp+3 signed 16 dir) * tmp+8 (signed 8 speed) >> 8 -> tmp+0/tmp+1
mulspeed:
  lda tmp+2
  sta tmp+4
  lda tmp+3
  sta tmp+5
  lda #0
  sta tmp+7                      ; sign flag
  lda tmp+3
  bpl @dp
  jsr neg45
  lda #1
  sta tmp+7
@dp:
  lda tmp+8
  bpl @sp
  lda tmp+7
  eor #1
  sta tmp+7
  lda tmp+8
  eor #$FF
  clc
  adc #1
  sta tmp+6
  jmp @mul
@sp:
  lda tmp+8
  sta tmp+6
@mul:
  lda #0
  sta mul
  sta mul+1
  sta mul+2
  ldx #8
@l:
  lsr tmp+6
  bcc @s
  clc
  lda mul
  adc tmp+4
  sta mul
  lda mul+1
  adc tmp+5
  sta mul+1
  lda mul+2
  adc #0
  sta mul+2
@s:
  asl tmp+4
  rol tmp+5
  dex
  bne @l
  lda mul+1
  sta tmp+0
  lda mul+2
  sta tmp+1
  lda tmp+7
  beq @done
  sec
  lda #0
  sbc tmp+0
  sta tmp+0
  lda #0
  sbc tmp+1
  sta tmp+1
@done:
  rts

neg45:
  sec
  lda #0
  sbc tmp+4
  sta tmp+4
  lda #0
  sbc tmp+5
  sta tmp+5
  rts

; ------------------------------------------------------------ palettes / hud
load_palettes:
  bit $2002
  lda #$3F
  sta $2006
  lda #$00
  sta $2006
  ldx #0
: lda pals,x
  sta $2007
  inx
  cpx #32
  bne :-
  rts

draw_hud:
  bit $2002
  lda #$23
  sta $2006
  lda #$C0
  sta $2006
  ldx #0
: lda hud_attr,x
  sta $2007
  inx
  cpx #64
  bne :-
  bit $2002
  lda #$23
  sta $2006
  lda #$00
  sta $2006
  ldx #0
: lda hud_line1,x
  cmp #$FF
  beq :+
  sta $2007
  inx
  bne :-
: bit $2002
  lda #$23
  sta $2006
  lda #$20
  sta $2006
  ldx #0
: lda hud_line2,x
  cmp #$FF
  beq :+
  sta $2007
  inx
  bne :-
: rts

; draw the "level cleared" overlay (reached the E1M1 exit)
draw_win:
  bit $2002
: bpl :-
  lda #0
  sta $2001
  lda #$21
  sta $2006
  lda #$68
  sta $2006
  ldx #0
: lda win_msg1,x
  cmp #$FF
  beq :+
  sta $2007
  inx
  bne :-
: bit $2002
  lda #$21
  sta $2006
  lda #$A8
  sta $2006
  ldx #0
: lda win_msg2,x
  cmp #$FF
  beq :+
  sta $2007
  inx
  bne :-
: lda ppumask_v
  sta $2001
  lda #0
  sta $2005
  sta $2005
  rts
win_msg1: .byte "  LEVEL  CLEARED", $FF
win_msg2: .byte "  CPU  AUTO-PLAY", $FF

; ------------------------------------------------------------ render
render:
  ldx #0
@col:
  stx colc
  lda dir
  sec
  sbc colc
  clc
  adc #16
  tax
  lda cos_lo,x
  sta rdx
  lda cos_hi,x
  sta rdx+1
  lda sin_lo,x
  sta rdy
  lda sin_hi,x
  sta rdy+1
  lda posx+1
  sta mapx
  lda posy+1
  sta mapy
  ; ---- X
  lda rdx+1
  bmi @xn
  lda #1
  sta stepx
  sec
  lda #0
  sbc posx
  sta diff
  jmp @xd
@xn:
  lda #$FF
  sta stepx
  lda posx
  sta diff
@xd:
  lda rdx
  sta tmp+4
  lda rdx+1
  sta tmp+5
  jsr abs45
  lda #$FF
  sta tmp+0
  sta tmp+1
  jsr div16
  lda tmp+0
  sta ddx
  lda tmp+1
  sta ddx+1
  lda diff
  sta tmp+6
  lda ddx
  sta tmp+0
  lda ddx+1
  sta tmp+1
  jsr sdist
  lda mul
  sta sdx
  lda mul+1
  sta sdx+1
  ; ---- Y
  lda rdy+1
  bmi @yn
  lda #1
  sta stepy
  sec
  lda #0
  sbc posy
  sta diff
  jmp @yd
@yn:
  lda #$FF
  sta stepy
  lda posy
  sta diff
@yd:
  lda rdy
  sta tmp+4
  lda rdy+1
  sta tmp+5
  jsr abs45
  lda #$FF
  sta tmp+0
  sta tmp+1
  jsr div16
  lda tmp+0
  sta ddy
  lda tmp+1
  sta ddy+1
  lda diff
  sta tmp+6
  lda ddy
  sta tmp+0
  lda ddy+1
  sta tmp+1
  jsr sdist
  lda mul
  sta sdy
  lda mul+1
  sta sdy+1
  ; ---- DDA
@dda:
  lda sdx+1
  cmp sdy+1
  bcc @tx
  bne @ty
  lda sdx
  cmp sdy
  bcc @tx
@ty:
  clc
  lda sdy
  adc ddy
  sta sdy
  lda sdy+1
  adc ddy+1
  sta sdy+1
  lda mapy
  clc
  adc stepy
  sta mapy
  lda #1
  sta side
  jmp @test
@tx:
  clc
  lda sdx
  adc ddx
  sta sdx
  lda sdx+1
  adc ddx+1
  sta sdx+1
  lda mapx
  clc
  adc stepx
  sta mapx
  lda #0
  sta side
@test:
  jsr wall_at
  beq @dda
  lda side
  bne @py
  sec
  lda sdx
  sbc ddx
  sta wdist
  lda sdx+1
  sbc ddx+1
  sta wdist+1
  jmp @have
@py:
  sec
  lda sdy
  sbc ddy
  sta wdist
  lda sdy+1
  sbc ddy+1
  sta wdist+1
@have:
  lda wdist
  sta tmp+0
  lda wdist+1
  sta tmp+1
  lsr tmp+1
  ror tmp+0
  lsr tmp+1
  ror tmp+0
  lsr tmp+1
  ror tmp+0
  lsr tmp+1
  ror tmp+0
  lsr tmp+1
  ror tmp+0
  lda tmp+1
  beq @zok
  lda #255
  bne @zst
@zok:
  lda tmp+0
@zst:
  ldx colc
  sta zbuf,x
  jsr draw_column
  ldx colc
  inx
  cpx #32
  bcs @end
  jmp @col
@end:
  rts

; abs of (tmp+4,tmp+5)
abs45:
  lda tmp+5
  bpl :+
  sec
  lda #0
  sbc tmp+4
  sta tmp+4
  lda #0
  sbc tmp+5
  sta tmp+5
: rts

; div16: num(tmp+0/1) / den(tmp+4/5) -> quot(tmp+0/1), rem(tmp+2/3)
div16:
  lda #0
  sta tmp+2
  sta tmp+3
  ldx #16
@l:
  asl tmp+0
  rol tmp+1
  rol tmp+2
  rol tmp+3
  lda tmp+2
  sec
  sbc tmp+4
  tay
  lda tmp+3
  sbc tmp+5
  bcc @s
  sta tmp+3
  sty tmp+2
  inc tmp+0
@s:
  dex
  bne @l
  rts

; div24: (tmp+0/1/2) / (tmp+4/5) -> quotient tmp+0/1/2, remainder in mul/mul+1
div24:
  lda #0
  sta mul
  sta mul+1
  ldx #24
@l:
  asl tmp+0
  rol tmp+1
  rol tmp+2
  rol mul
  rol mul+1
  lda mul
  sec
  sbc tmp+4
  tay
  lda mul+1
  sbc tmp+5
  bcc @s
  sta mul+1
  sty mul
  inc tmp+0
@s:
  dex
  bne @l
  rts

; sdist: tmp+6(8b) * tmp+0/tmp+1(16b) >> 8 -> mul (24-bit product)
sdist:
  lda #0
  sta mul
  sta mul+1
  sta mul+2
  sta tmp+2
  ldx #8
@l:
  lsr tmp+6
  bcc @s
  clc
  lda mul
  adc tmp+0
  sta mul
  lda mul+1
  adc tmp+1
  sta mul+1
  lda mul+2
  adc tmp+2
  sta mul+2
@s:
  asl tmp+0
  rol tmp+1
  rol tmp+2
  dex
  bne @l
  lda mul+1
  sta mul
  lda mul+2
  sta mul+1
  rts

wall_at:
  lda mapx
  cmp #MAP_W
  bcs @solid
  lda mapy
  cmp #MAP_H
  bcs @solid
  tay
  asl
  tay
  lda rowbase,y
  sta tmp+0
  lda rowbase+1,y
  sta tmp+1
  clc
  lda tmp+0
  adc mapx
  sta tmp+0
  lda tmp+1
  adc #0
  sta tmp+1
  clc
  lda #<map_walls
  adc tmp+0
  sta ptr
  lda #>map_walls
  adc tmp+1
  sta ptr+1
  ldy #0
  lda (ptr),y
  rts
@solid:
  lda #1
  rts

draw_column:
  lda #<K_WALL
  sta tmp+0
  lda #>K_WALL
  sta tmp+1
  lda wdist
  sta tmp+4
  lda wdist+1
  sta tmp+5
  jsr div16
  lda tmp+0
  cmp #VIEW_H
  bcc :+
  lda #VIEW_H
: sta tmp+6
  lsr a
  sta tmp+7
  lda #12
  sec
  sbc tmp+7
  bcs :+
  lda #0
: sta wtop
  lda #12
  clc
  adc tmp+7
  cmp #VIEW_H
  bcc :+
  lda #VIEW_H
: sta wbot
  lda wdist+1
  lsr a
  lsr a
  lsr a
  cmp #4
  bcc :+
  lda #3
: tay
  lda wall_shade_tbl,y
  sta tmp+7
  clc
  lda #<fb
  adc colc
  sta ptr
  lda #>fb
  adc #0
  sta ptr+1
  lda #0
  sta tmp+9
@row:
  lda tmp+9
  cmp wtop
  bcc @ceil
  lda tmp+9
  cmp wbot
  bcs @flo
  lda tmp+7
  jmp @put
@ceil:
  lda floor_tile+1
  jmp @put
@flo:
  lda floor_tile
@put:
  ldy #0
  sta (ptr),y
  clc
  lda ptr
  adc #32
  sta ptr
  lda ptr+1
  adc #0
  sta ptr+1
  inc tmp+9
  lda tmp+9
  cmp #VIEW_H
  bcc @row
  rts

; ------------------------------------------------------------ blit framebuffer -> nametable
blit:
: bit $2002
  bpl :-
  lda #0
  sta $2001
  bit $2002
  lda #$20
  sta $2006
  lda #$00
  sta $2006
  ldx #0
: lda fb,x
  sta $2007
  inx
  bne :-
: lda fb+256,x
  sta $2007
  inx
  bne :-
: lda fb+512,x
  sta $2007
  inx
  bne :-
  jsr hud_stats
  lda ppuctrl_v
  sta $2000
  lda #0
  sta $2005
  sta $2005
  lda ppumask_v
  sta $2001
  rts

pals:
  .byte $0F,$07,$17,$27, $0F,$1A,$2A,$3A, $0F,$00,$10,$30, $0F,$16,$27,$30
  .byte $0F,$07,$17,$37, $0F,$0A,$1A,$2A, $0F,$06,$16,$26, $0F,$00,$10,$30
hud_attr:
  .byte 0,0,0,0,0,0,0,0, 0,0,0,0,0,0,0,0
  .byte 0,0,0,0,0,0,0,0, 0,0,0,0,0,0,0,0
  .byte 0,0,0,0,0,0,0,0, 0,0,0,0,0,0,0,0
  .byte 0,0,0,0,0,0,0,0, 0,0,0,0,0,0,0,0
  .byte 0,0,0,0,0,0,0,0, 0,0,0,0,0,0,0,0
  .byte 0,0,0,0,0,0,0,0, 0,0,0,0,0,0,0,0
  .byte $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF
  .byte $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF
hud_line1: .byte " HEALTH 100    ARMOR 0", $FF
hud_line2: .byte " AMMO 50       E1M1 HANGAR", $FF

; ============================================================ monsters
; mul16: (tmp+2/3) * (tmp+4/5) -> mul..mul+3 (32-bit)
mul16:
  lda #0
  sta mul
  sta mul+1
  sta mul+2
  sta mul+3
  sta tmp+6
  ldx #16
@l:
  lsr tmp+5
  ror tmp+4
  bcc @s
  clc
  lda mul
  adc tmp+2
  sta mul
  lda mul+1
  adc tmp+3
  sta mul+1
  lda mul+2
  adc tmp+6
  sta mul+2
  lda mul+3
  adc #0
  sta mul+3
@s:
  asl tmp+2
  rol tmp+3
  rol tmp+6
  dex
  bne @l
  rts

; smul16: signed (tmp+2/3) * signed (tmp+4/5) -> mul..mul+3 (32-bit)
smul16:
  lda #0
  sta mang
  lda tmp+3
  bpl :+
  inc mang
  jsr neg23
:
  lda tmp+5
  bpl :+
  inc mang
  jsr neg45
:
  jsr mul16
  lda mang
  and #1
  beq :+
  sec
  lda #0
  sbc mul
  sta mul
  lda #0
  sbc mul+1
  sta mul+1
  lda #0
  sbc mul+2
  sta mul+2
  lda #0
  sbc mul+3
  sta mul+3
:
  rts
neg23:
  sec
  lda #0
  sbc tmp+2
  sta tmp+2
  lda #0
  sbc tmp+3
  sta tmp+3
  rts

absb:
  cmp #$80
  bcc :+
  eor #$FF
  clc
  adc #1
: rts

init_monsters:
  lda map_data+2
  sta mnum
  lda #<(map_data+3250)
  sta ptr
  lda #>(map_data+3250)
  sta ptr+1
  ldx #0
@l:
  cpx mnum
  bcs @done
  ldy #0
  lda (ptr),y
  sta mtype,x
  ldy #1
  lda (ptr),y
  sta mcx
  iny
  lda (ptr),y
  sta mcy
  asl mcx
  rol mcy
  asl mcx
  rol mcy
  lda mcx
  sta mx,x
  lda mcy
  sta mx+29,x
  iny
  lda (ptr),y
  sta mcx
  iny
  lda (ptr),y
  sta mcy
  asl mcx
  rol mcy
  asl mcx
  rol mcy
  lda mcx
  sta my,x
  lda mcy
  sta my+29,x
  lda mtype,x
  cmp #MT_SGT
  beq @sgt
  cmp #MT_IMP
  beq @imp
  lda #20
  bne @seth
@sgt:
  lda #30
  bne @seth
@imp:
  lda #60
@seth:
  sta mhp,x
  lda #1
  sta mstate,x
  lda #0
  sta mtimer,x
  clc
  lda ptr
  adc #6
  sta ptr
  lda ptr+1
  adc #0
  sta ptr+1
  inx
  jmp @l
@done:
  rts

; calc_mon: transform monster mi to view space.
;   sets mfwd (forward 8.8), mcell (depth cells), mcol (screen column)
;   returns carry set if on screen, clear otherwise.
calc_mon:
  ldx mi
  lda mx,x
  sec
  sbc posx
  sta mcx
  lda mx+29,x
  sbc posx+1
  sta mcx+1
  lda my,x
  sec
  sbc posy
  sta mcy
  lda my+29,x
  sbc posy+1
  sta mcy+1
  lda mcx+1
  jsr absb
  cmp #20
  bcc :+
  jmp cm_bad
:
  lda mcy+1
  jsr absb
  cmp #20
  bcc :+
  jmp cm_bad
:
  ldx dir
  lda cos_lo,x
  sta tmp+4
  lda cos_hi,x
  sta tmp+5
  lda mcx
  sta tmp+2
  lda mcx+1
  sta tmp+3
  jsr smul16
  lda mul+1
  sta mfwd
  lda mul+2
  sta mfwd+1
  ldx dir
  lda sin_lo,x
  sta tmp+4
  lda sin_hi,x
  sta tmp+5
  lda mcy
  sta tmp+2
  lda mcy+1
  sta tmp+3
  jsr smul16
  clc
  lda mfwd
  adc mul+1
  sta mfwd
  lda mfwd+1
  adc mul+2
  sta mfwd+1
  lda mfwd+1
  bpl :+
  jmp cm_bad
:
  cmp #20
  bcc :+
  jmp cm_bad
:
  sta mcell
  ; side = dy*cos - dx*sin  (offset to the viewer's right)
  ldx dir
  lda sin_lo,x
  sta tmp+4
  lda sin_hi,x
  sta tmp+5
  lda mcx
  sta tmp+2
  lda mcx+1
  sta tmp+3
  jsr smul16
  lda mul+1
  sta mrt
  lda mul+2
  sta mrt+1
  ldx dir
  lda cos_lo,x
  sta tmp+4
  lda cos_hi,x
  sta tmp+5
  lda mcy
  sta tmp+2
  lda mcy+1
  sta tmp+3
  jsr smul16
  sec
  lda mul+1
  sbc mrt
  sta mrt
  lda mul+2
  sbc mrt+1
  sta mrt+1
  ; sign flag + magnitude
  lda #0
  sta mcol
  lda mrt+1
  bpl :+
  lda #1
  sta mcol
  sec
  lda #0
  sbc mrt
  sta mrt
  lda #0
  sbc mrt+1
  sta mrt+1
:
  lda mrt
  sta tmp+2
  lda mrt+1
  sta tmp+3
  lda #40                       ; 256/(2*pi) ~ 40.7: angle-units per unit slope
  sta tmp+4
  lda #0
  sta tmp+5
  jsr mul16                     ; numerator = |L| * 40  (24-bit)
  lda mul
  sta tmp+0
  lda mul+1
  sta tmp+1
  lda mul+2
  sta tmp+2
  lda mfwd
  sta tmp+4
  lda mfwd+1
  sta tmp+5
  jsr div24
  lda tmp+1
  bne cm_bad
  lda tmp+0
  cmp #16
  bcs cm_bad
  ldx mcol
  bne @neg
  sta tmp+2
  lda #16
  sec
  sbc tmp+2
  sta mcol
  sec
  rts
@neg:
  clc
  adc #16
  sta mcol
  sec
  rts
cm_bad:
  clc
  rts

draw_monsters:
  ldx #0
  lda #$F8
dm_clr:
  sta $0200,x
  inx
  bne dm_clr
  lda #0
  sta mprox
  ldx #0
  stx mi
dm_loop:
  ldx mi
  cpx mnum
  bcs dm_gun
  lda mprox
  cmp #60
  bcs dm_gun
  jsr draw_one_mon
  inc mi
  jmp dm_loop
dm_gun:
  ldx mprox
  lda #VIEW_H*8-7
  sta $0200,x
  inx
  lda #GUN
  sta $0200,x
  inx
  lda #3
  sta $0200,x
  inx
  lda #124
  sta $0200,x
  rts

draw_one_mon:
  lda mprox
  cmp #60
  bcc :+
  rts
:
  ldx mi
  lda mstate,x
  bne :+
  rts
:
  jsr calc_mon
  bcs :+
  rts
:
  lda mfwd+1
  asl a
  asl a
  asl a
  sta tmp+6
  lda mfwd
  lsr a
  lsr a
  lsr a
  lsr a
  lsr a
  ora tmp+6
  ldx mcol
  cmp zbuf,x
  bcc :+
  rts
:
  ldx mi
  lda mtype,x
  jsr mon_kind                       ; tmp+0 = tiles offset, tmp+1 = palette attr
  ldy mcell
  lda mon_base,y
  sec
  sbc #1
  asl a
  asl a
  asl a
  sec
  sbc #8                             ; top of the 16px sprite
  sta tmp+2                          ; Ytop
  lda mcol
  asl a
  asl a
  asl a
  sec
  sbc #4
  sta tmp+3                          ; Xleft
  ldx mprox
  lda #0
  sta tmp+4
dmon_oam:
  lda tmp+4
  and #2
  beq @yt
  lda tmp+2
  clc
  adc #8
  jmp @ys
@yt:
  lda tmp+2
@ys:
  sta $0200,x
  inx
  lda tmp+4
  clc
  adc tmp+0
  tay
  lda mon_tiles,y
  sta $0200,x
  inx
  lda tmp+1
  sta $0200,x
  inx
  lda tmp+4
  and #1
  beq @xl
  lda tmp+3
  clc
  adc #8
  jmp @xs
@xl:
  lda tmp+3
@xs:
  sta $0200,x
  inx
  inc tmp+4
  lda tmp+4
  cmp #4
  bcc dmon_oam
  stx mprox
  rts

; in: A = mtype. out: tmp+0 = tiles offset (0/4/8), tmp+1 = palette attr
mon_kind:
  cmp #MT_SGT
  beq @s
  cmp #MT_IMP
  beq @i
  lda #1
  sta tmp+1
  lda #0
  sta tmp+0
  rts
@s:
  lda #2
  sta tmp+1
  lda #4
  sta tmp+0
  rts
@i:
  lda #3
  sta tmp+1
  lda #8
  sta tmp+0
  rts

; A = damage -> subtract from health
hurt_player:
  sta mcell2
  lda health
  sec
  sbc mcell2
  bcs :+
  lda #0
: sta health
  rts

; fire the pistol (button A) at the nearest monster near screen centre
player_fire:
  lda wcool
  beq :+
  dec wcool
  rts
:
  lda pad
  and #BTN_A
  beq pf_done
  lda ammo
  beq pf_done
  dec ammo
  lda #7
  sta wcool
  lda #255
  sta mbest
  ldx #0
  stx mi
pf_loop:
  ldx mi
  cpx mnum
  bcs pf_shoot
  lda mstate,x
  beq pf_next
  jsr calc_mon
  bcc pf_next
  lda mcol
  sec
  sbc #16
  bpl :+
  eor #$FF
  clc
  adc #1
:
  cmp #2
  bcs pf_next
  lda mfwd+1
  asl a
  asl a
  asl a
  sta tmp+6
  lda mfwd
  lsr a
  lsr a
  lsr a
  lsr a
  lsr a
  ora tmp+6
  ldx mcol
  cmp zbuf,x
  bcs pf_next
  lda mcell
  cmp mbest
  bcs pf_next
  lda mcell
  sta mbest
  lda mi
  sta mtarget
pf_next:
  inc mi
  jmp pf_loop
pf_shoot:
  lda mbest
  cmp #255
  beq pf_done
  ldx mtarget
  lda mhp,x
  sec
  sbc #10
  bcs :+
  lda #0
: sta mhp,x
  bne pf_done
  lda #0
  sta mstate,x
pf_done:
  rts

; monster AI: idle -> activate on proximity -> chase -> attack
mon_update:
  ldx #0
  stx mi
mu_loop:
  ldx mi
  cpx mnum
  bcc :+
  jmp mu_done
:
  lda mstate,x
  bne :+
  jmp mu_next
:
  lda mx,x
  sec
  sbc posx
  sta mcx
  lda mx+29,x
  sbc posx+1
  sta mcx+1
  lda my,x
  sec
  sbc posy
  sta mcy
  lda my+29,x
  sbc posy+1
  sta mcy+1
  lda mcx+1
  jsr absb
  sta mcell
  lda mcy+1
  jsr absb
  cmp mcell
  bcc :+
  sta mcell
:
  lda mtimer,x
  beq :+
  dec mtimer,x
:
  lda mstate,x
  cmp #2
  beq mu_active
  lda mcell
  cmp #MON_RANGE
  bcc :+
  jmp mu_next
:
  lda #2
  sta mstate,x
mu_active:
  lda mcell
  cmp #MON_ATK
  bcc :+
  jmp mu_move
:
  lda mtimer,x
  beq :+
  jmp mu_next
:
  ; require line of sight: the midpoint cell must be open
  clc
  lda posx
  adc mx,x
  sta tmp+0
  lda posx+1
  adc mx+29,x
  sta tmp+1
  lsr tmp+1
  ror tmp+0
  lda tmp+1
  sta tmp+6
  clc
  lda posy
  adc my,x
  sta tmp+0
  lda posy+1
  adc my+29,x
  sta tmp+1
  lsr tmp+1
  ror tmp+0
  lda tmp+1
  sta tmp+7
  jsr probe
  beq :+
  jmp mu_next
:
  lda #40
  sta mtimer,x
  ldx mi
  lda mtype,x
  cmp #MT_SGT
  beq @d6
  cmp #MT_IMP
  beq @d9
  lda #4
  bne @hurt
@d6:
  lda #6
  bne @hurt
@d9:
  lda #9
@hurt:
  jsr hurt_player
  jmp mu_next
mu_move:
  lda mcx+1
  bmi @mxpos
  lda mx,x
  sec
  sbc #MON_SPEED
  sta mmx
  lda mx+29,x
  sbc #0
  sta mmx+1
  jmp @xchk
@mxpos:
  lda mx,x
  clc
  adc #MON_SPEED
  sta mmx
  lda mx+29,x
  adc #0
  sta mmx+1
@xchk:
  lda mmx+1
  sta tmp+6
  lda my+29,x
  sta tmp+7
  jsr probe
  bne @ymove
  lda mmx
  sta mx,x
  lda mmx+1
  sta mx+29,x
@ymove:
  lda mcy+1
  bmi @mypos
  lda my,x
  sec
  sbc #MON_SPEED
  sta mmy
  lda my+29,x
  sbc #0
  sta mmy+1
  jmp @ychk
@mypos:
  lda my,x
  clc
  adc #MON_SPEED
  sta mmy
  lda my+29,x
  adc #0
  sta mmy+1
@ychk:
  lda mx+29,x
  sta tmp+6
  lda mmy+1
  sta tmp+7
  jsr probe
  bne mu_next
  lda mmy
  sta my,x
  lda mmy+1
  sta my+29,x
mu_next:
  inc mi
  jmp mu_loop
mu_done:
  rts

; write health/ammo digits into the HUD (called with rendering off)
hud_stats:
  bit $2002
  lda #$23
  sta $2006
  lda #$08
  sta $2006
  lda health
  jsr put3
  bit $2002
  lda #$23
  sta $2006
  lda #$26
  sta $2006
  lda ammo
  jsr put2
  rts
put2:
  ldx #0
@t: cmp #10
  bcc @o
  sec
  sbc #10
  inx
  jmp @t
@o:
  pha
  txa
  clc
  adc #FONT0
  sta $2007
  pla
  clc
  adc #FONT0
  sta $2007
  rts
put3:
  ldx #0
@h: cmp #100
  bcc @t2
  sec
  sbc #100
  inx
  jmp @h
@t2:
  pha
  txa
  clc
  adc #FONT0
  sta $2007
  pla
  jsr put2
  rts
.include "data.inc"

.segment "VECTORS"
  .word nmi, reset, irq
