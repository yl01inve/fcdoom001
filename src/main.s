; FCDOOM001 - "FACEDOOM" - simplified first-person shooter for NROM-256 (mapper 0).
; Copyright (C) 2026 fcdoom001 team (deepseek + glm + muse). GPL-3.0-only.
; No mapper, no expansion audio, no cart RAM, no CHR-ROM banking.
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

G_TITLE=0
G_PLAY=1
G_OVER=2

MAXHP=80
FIRE_CD=8
SPAWN_GAP=45
MAXAMMO=6
RELOAD=42
SPAWN_GRACE=26
BITE_TELE=34

.segment "HEADER"
  .byte $4E,$45,$53,$1A, 2, 1, $00, $00      ; "NES": 32K PRG, 8K CHR, mapper 0
.segment "CHARS"
  .incbin "chr.bin"

.segment "ZEROPAGE"
frame:      .res 1
nmi_ready:  .res 1
ppumask_v:  .res 1
ppuctrl_v:  .res 1
shake:      .res 1
rng:        .res 2
ptr:        .res 2
tmp:        .res 4
dv_lo:      .res 1
dv_hi:      .res 1
pad:        .res 2
padprev:    .res 2
padnew:     .res 2
oam_i:      .res 1
m_ox:       .res 1
m_oy:       .res 1
m_face:     .res 1
m_pal:      .res 1
m_dx:       .res 1
m_dy:       .res 1
m_tile:     .res 1
m_attr:     .res 1
vlen:       .res 1
gstate:     .res 1
paused:     .res 1
btimer:     .res 1
hp:         .res 1
score:      .res 2
wave:       .res 1
aim:        .res 1
firecd:     .res 1
flash_t:    .res 1
ammo:       .res 1
reload_t:   .res 1
pain:       .res 1
painpal:    .res 1
mapmode:    .res 1
spawn_left: .res 1
spawn_timer:.res 1
espeed:     .res 1
loopd:      .res 1
loopl:      .res 1
e_act:      .res 3
e_depth:    .res 3
e_hp:       .res 3
e_timer:    .res 3
e_hurt:     .res 3
e_bite:     .res 3
b_act:      .res 1
b_hp:       .res 1
b_y:        .res 1
fx_t:       .res 6
fx_x:       .res 6
fx_y:       .res 6
mus_on:     .res 1
mus_step:   .res 1
mus_t:      .res 1
sfx_p:      .res 1
sfx_pt:     .res 1

.segment "BSS"
vbuf:       .res 128
msgbuf:     .res 32
bbuf:       .res 16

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
  txa
: sta $00,x
  sta $0100,x
  sta $0300,x
  sta $0400,x
  sta $0500,x
  sta $0600,x
  sta $0700,x
  inx
  bne :-
: bit $2002
  bpl :-
  lda #$1D
  sta rng
  lda #$A7
  sta rng+1
  jsr sound_init
  lda #%10010000
  sta ppuctrl_v
  jsr goto_title

main_loop:
: lda nmi_ready
  bne :-
  jsr read_pads
  jsr rand
  lda #0
  sta vlen
  sta vbuf
  lda gstate
  cmp #G_TITLE
  beq @title
  cmp #G_PLAY
  beq @play
  jsr step_over
  jsr draw_over
  jmp @post
@title:
  jsr step_title
  jsr draw_title
  jmp @post
@play:
  jsr step_play
  jsr draw_play
@post:
  lda #1
  sta nmi_ready
  jmp main_loop

nmi:
  pha
  txa
  pha
  tya
  pha
  lda nmi_ready
  beq @audio
  lda #0
  sta $2003
  lda #>$0200
  sta $4014
  ldx #0
@blk:
  lda vbuf,x
  beq @flushed
  bit $2002
  sta $2006
  lda vbuf+1,x
  sta $2006
  ldy vbuf+2,x
  inx
  inx
  inx
@byte:
  lda vbuf,x
  sta $2007
  inx
  dey
  bne @byte
  beq @blk
@flushed:
  lda #0
  sta vbuf
  bit $2002
  lda ppuctrl_v
  sta $2000
  lda #0
  sta $2005
  lda shake
  beq @noshake
  dec shake
  and #2
  clc
  adc #1
@noshake:
  sta $2005
  lda ppumask_v
  ldx pain
  beq :+
  ora #$20                ; red colour emphasis = pain flash
: sta $2001
  lda #0
  sta nmi_ready
@audio:
  lda ppumask_v
  beq :+
  lda ppuctrl_v
  sta $2000
:
  inc frame
  jsr sound_tick
  pla
  tay
  pla
  tax
  pla
irq:
  rti

; ------------------------------------------------------------ utilities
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
  ldx #1
: lda padprev,x
  eor #$FF
  and pad,x
  sta padnew,x
  dex
  bpl :-
  rts
strobe:
  lda #1
  sta $4016
  sta pad+1
  lsr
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

rand:
  ldy #3
: lda rng
  asl
  rol rng+1
  bcc :+
  eor #$39
: sta rng
  dey
  bne :--
  lda rng
  eor rng+1
  rts

vpush:                      ; A=hi Y=lo tmp=len, data from (ptr)
  ldx vlen
  sta vbuf,x
  tya
  sta vbuf+1,x
  lda tmp
  sta vbuf+2,x
  ldy #0
: lda (ptr),y
  sta vbuf+3,x
  inx
  iny
  cpy tmp
  bne :-
  inx
  inx
  inx
  stx vlen
  lda #0
  sta vbuf,x
  rts

screen_off:
: lda nmi_ready
  bne :-
  lda #0
  sta $2001
  sta ppumask_v
  sta shake
  rts
screen_on:
  lda #0
  sta vlen
  sta vbuf
  lda #%00011110
  sta ppumask_v
  lda ppuctrl_v
  sta $2000
  rts
load_nametable:             ; (ptr) -> $2000
  bit $2002
  lda #$20
  sta $2006
  lda #0
  sta $2006
  ldx #4
  ldy #0
: lda (ptr),y
  sta $2007
  iny
  bne :-
  inc ptr+1
  dex
  bne :-
  rts
load_palettes:
  bit $2002
  lda #$3F
  sta $2006
  lda #$00
  sta $2006
  ldx #0
: lda bg_pals,x
  sta $2007
  inx
  cpx #32
  bne :-
  rts
push_pain_pal:
  lda #<pain_pals
  sta ptr
  lda #>pain_pals
  sta ptr+1
  jmp push_pal
push_norm_pal:
  lda #<bg_pals
  sta ptr
  lda #>bg_pals
  sta ptr+1
push_pal:                   ; queue a 32-byte palette write at $3F00
  lda #32
  sta tmp
  lda #$3F
  ldy #$00
  jmp vpush

flush_now:
  ldx #0
@blk:
  lda vbuf,x
  beq @done
  bit $2002
  sta $2006
  lda vbuf+1,x
  sta $2006
  ldy vbuf+2,x
  inx
  inx
  inx
: lda vbuf,x
  sta $2007
  inx
  dey
  bne :-
  beq @blk
@done:
  lda #0
  sta vbuf
  sta vlen
  rts

bg_pals:                    ; pal0 HUD, pal1 corridor, pal2 metal, pal3 accent
  .byte $0F,$30,$10,$30, $0F,$07,$17,$27, $0F,$10,$30,$27, $0F,$16,$27,$30
spr_pals:                   ; pal0 reticle, pal1 demon, pal2 boss, pal3 flash/empty
  .byte $0F,$27,$37,$30, $0F,$06,$16,$28, $0F,$04,$14,$24, $0F,$10,$28,$30
pain_pals:                  ; everything blood-red, used for the damage flash
  .byte $0F,$16,$26,$36, $0F,$16,$26,$36, $0F,$16,$26,$36, $0F,$16,$26,$36
  .byte $0F,$16,$26,$36, $0F,$16,$26,$36, $0F,$16,$26,$36, $0F,$16,$26,$36

; ------------------------------------------------------------ title
goto_title:
  jsr screen_off
  lda #G_TITLE
  sta gstate
  sta paused
  lda #0
  sta btimer
  sta aim
  lda #<nt_title
  sta ptr
  lda #>nt_title
  sta ptr+1
  jsr load_nametable
  jsr load_palettes
  lda #1
  jsr music_start
  jmp screen_on

step_title:
  lda padnew
  and #BTN_START|BTN_A
  beq :+
  jsr goto_play
: rts

draw_title:
  jsr oam_clear
  ldx #0
: stx tmp+3
  lda tdemon_x,x
  sta m_ox
  lda frame
  lsr
  lsr
  lsr
  and #1
  asl
  clc
  adc #6           ; enemy_meta_tbl[6] (depth2 walk0) + anim
  tay
  lda enemy_meta_tbl,y
  sta ptr
  lda enemy_meta_tbl+1,y
  sta ptr+1
  lda #104
  sta m_oy
  jsr draw_meta
  ldx tmp+3
  inx
  cpx #3
  bcc :-
  ; reticle in the centre
  lda #125
  sta m_ox
  lda #60
  sta m_oy
  jsr draw_crosshair
  rts

; ------------------------------------------------------------ play setup
goto_play:
  jsr screen_off
  lda #G_PLAY
  sta gstate
  lda #0
  sta paused
  lda #MAXHP
  sta hp
  lda #MAXAMMO
  sta ammo
  lda #0
  sta reload_t
  sta pain
  sta painpal
  sta mapmode
  sta score
  sta score+1
  sta wave
  sta aim
  sta firecd
  sta flash_t
  sta btimer
  sta b_act
  ldx #2
: sta e_act,x
  sta e_bite,x
  dex
  bpl :-
  ldx #5
: sta fx_t,x
  dex
  bpl :-
  jsr new_wave
  lda #<nt_game
  sta ptr
  lda #>nt_game
  sta ptr+1
  jsr load_nametable
  jsr load_palettes
  lda #0
  sta vlen
  sta vbuf
  jsr queue_hud
  jsr flush_now
  lda #2
  jsr music_start
  jmp screen_on

goto_over:
  lda #G_OVER
  sta gstate
  jsr music_stop
  jsr set_over_banner
  rts

step_over:
  lda padnew
  and #BTN_START|BTN_A
  beq :+
  jsr goto_title
: rts

; ------------------------------------------------------------ play step
step_play:
  lda padnew
  and #BTN_START
  beq :+
  lda paused
  eor #1
  sta paused
  lda #2
  jsr sfx
: lda btimer
  beq :+
  dec btimer
: lda firecd
  beq :+
  dec firecd
: lda flash_t
  beq :+
  dec flash_t
: lda pain
  beq @poff
  dec pain
  lda painpal
  bne :+
  lda #1
  sta painpal
  jsr push_pain_pal
  jmp :+
@poff:
  lda painpal
  beq :+
  lda #0
  sta painpal
  jsr push_norm_pal
: lda reload_t
  beq :+
  dec reload_t
  bne :+
  lda #MAXAMMO
  sta ammo
  lda #2
  jsr sfx
:
  lda paused
  beq :+
  rts
: lda padnew
  and #BTN_SEL
  beq :+
  jsr toggle_map
: lda padnew
  and #BTN_LEFT
  beq :+
  lda aim
  beq :+
  dec aim
  lda #2
  jsr sfx
: lda padnew
  and #BTN_RIGHT
  beq :+
  lda aim
  cmp #2
  beq :+
  inc aim
  lda #2
  jsr sfx
:
  lda padnew
  and #BTN_A|BTN_B
  beq :+
  lda firecd
  bne :+
  lda ammo
  beq :+
  jsr fire
:
  jsr step_enemies
  jsr step_spawn
  jsr step_boss
  ldx #5
: lda fx_t,x             ; blood: age, then drip downward under gravity
  beq @fxn
  dec fx_t,x
  lda fx_t,x
  cmp #11
  bcs @fxn
  lda fx_y,x
  cmp #232
  bcs @fxn
  inc fx_y,x
@fxn:
  dex
  bpl :-
  jsr step_wave
  lda mapmode
  bne :+
  jsr queue_hud
:
  lda hp
  bne :+
  jmp goto_over
: rts

toggle_map:
  jsr screen_off          ; rendering off: safe to stream a full nametable
  lda mapmode
  eor #1
  sta mapmode
  bne @mmap
  lda #<nt_game
  sta ptr
  lda #>nt_game
  sta ptr+1
  jmp @load
@mmap:
  lda #<nt_map
  sta ptr
  lda #>nt_map
  sta ptr+1
@load:
  jsr load_nametable
  jsr screen_on
  lda #2
  jmp sfx

fire:
  lda #FIRE_CD
  sta firecd
  lda #8
  sta flash_t
  lda ammo
  sec
  sbc #1
  sta ammo
  bne :+
  lda #RELOAD
  sta reload_t
: lda #1
  jsr sfx
  ; boss?
  lda b_act
  beq @enemy
  lda aim
  cmp #1
  bne @enemy
  dec b_hp
  bne @ret
  lda #0
  sta b_act
  lda #$E8                ; +1000 ($03E8)
  jsr add_score_lo
  lda #$03
  jsr add_score
  lda #2
  jsr sfx
  lda #128
  ldy #120
  jsr gore_burst
  jmp @ret
@enemy:
  ldx aim
  lda e_act,x
  beq @ret
  ; screen centre of the target: lane_x[depth*3+lane], depth_y[depth]
  lda e_depth,x
  sta tmp+3               ; depth
  asl
  clc
  adc tmp+3               ; depth*3
  clc
  adc aim                 ; + lane
  tay
  lda lane_x,y
  sta tmp+0
  lda e_depth,x
  tay
  lda depth_y,y
  sta tmp+1
  dec e_hp,x
  bne @hurt
  lda #0
  sta e_act,x
  lda e_depth,x
  tay
  lda depth_score,y
  jsr add_score_lo
  lda #2
  jsr sfx
  lda tmp+0
  ldy tmp+1
  jsr gore_burst
  jmp @ret
@hurt:
  lda #6
  sta e_hurt,x
  lda tmp+0
  ldy tmp+1
  jsr add_blood
@ret:
  rts

depth_score: .byte 50, 100, 150
tdemon_x:    .byte 72, 112, 152

; ------------------------------------------------------------ enemies
step_enemies:
  ldx #0
@e:
  lda e_act,x
  beq @n
  lda e_bite,x            ; mid-lunge: count down the telegraph, then bite
  beq @nod
  dec e_bite,x
  bne @n
  lda hp
  sec
  sbc #12
  bcs :+
  lda #0
: sta hp
  lda #6
  sta shake
  lda #12
  sta pain
  lda #0
  sta e_act,x
  lda #3
  jsr sfx
  jmp @n
@nod:
  lda e_hurt,x
  beq :+
  dec e_hurt,x
  jmp @n
: dec e_timer,x
  bne @n
  inc e_depth,x
  lda e_depth,x
  cmp #3
  bcs @reach
  lda espeed
  sta e_timer,x
  jmp @n
@reach:                     ; reached the near band: lunge instead of instant bite
  dec e_depth,x
  lda #BITE_TELE
  sta e_bite,x
@n:
  inx
  cpx #3
  bcc @e
  rts

step_spawn:
  lda spawn_left
  beq @done
  lda spawn_timer
  beq @go
  dec spawn_timer
  rts
@go:
  jsr free_lane
  bcs @done
  lda #1
  sta e_act,x
  lda #0
  sta e_depth,x
  lda #SPAWN_GRACE
  sta e_hurt,x
  lda #0
  sta e_bite,x
  lda #1
  sta e_hp,x
  lda espeed
  sta e_timer,x
  dec spawn_left
  lda #3
  jsr sfx
  lda #SPAWN_GAP
  sta spawn_timer
@done:
  rts

free_lane:                  ; C set if none free, else X=lane
  jsr rand
  and #3
: cmp #3
  bcc :+
  lda #0
: tay
  ldx #3
@loop:
  lda e_act,y
  beq @found
  iny
  cpy #3
  bcc :+
  ldy #0
: dex
  bne @loop
  sec
  rts
@found:
  tya
  tax
  clc
  rts

step_boss:
  lda b_act
  beq @d
  lda frame
  and #7
  bne @d
  inc b_y
  lda b_y
  cmp #150
  bcc @d
  lda hp
  sec
  sbc #20
  bcs :+
  lda #0
: sta hp
  lda #8
  sta shake
  lda #12
  sta pain
  lda #3
  jsr sfx
  lda #0
  sta b_act
@d:
  rts

step_wave:
  lda spawn_left
  bne @d
  lda b_act
  bne @d
  ldx #0
: lda e_act,x
  bne @d
  inx
  cpx #3
  bcc :-
  lda btimer
  bne @d
  jsr new_wave
@d:
  rts

new_wave:
  inc wave
  lda wave
  and #3
  bne @normal
  lda #1
  sta b_act
  lda #8
  sta b_hp
  lda #84
  sta b_y
  lda #0
  sta spawn_left
  jmp @banner
@normal:
  lda #0
  sta b_act
  lda wave
  clc
  adc #4
  cmp #11
  bcc :+
  lda #10
: sta spawn_left
  lda #20
  sta spawn_timer
  lda wave
  asl
  asl
  sta tmp
  lda #55
  sec
  sbc tmp
  cmp #22
  bcs :+
  lda #22
: sta espeed
@banner:
  lda #100
  sta btimer
  jsr set_banner
  lda #4
  jsr sfx
  rts

; ------------------------------------------------------------ blood / score
add_blood:                  ; A=x centre, Y=y centre -> one droplet (fresh splat)
  sta tmp+0
  sty tmp+1
  ldx #5
: lda fx_t,x
  beq :+
  dex
  bpl :-
  rts
: lda tmp+0
  sta fx_x,x
  lda tmp+1
  sta fx_y,x
  lda #20
  sta fx_t,x
  rts

gore_burst:                 ; A=x centre, Y=y centre -> a spray of droplets
  sta tmp+2
  sty tmp+3
  lda #0
  sta loopd               ; add_blood clobbers X/Y, so count in RAM
@gl:
  ldy loopd
  lda tmp+2
  clc
  adc goff_x,y
  sta tmp+0
  lda tmp+3
  clc
  adc goff_y,y
  tay
  lda tmp+0
  jsr add_blood
  inc loopd
  lda loopd
  cmp #6
  bcc @gl
  rts

goff_x: .byte $F8,$FC,$00,$04,$08,$02      ; -8,-4,0,+4,+8,+2
goff_y: .byte $00,$02,$FC,$02,$00,$04      ; 0,+2,-4,+2,0,+4

add_score_lo:               ; A = points (0..255), adds to binary score
  clc
  adc score
  sta score
  bcc :+
  inc score+1
: rts
add_score:                  ; A = hi byte
  clc
  adc score+1
  sta score+1
  rts

; ------------------------------------------------------------ banner / HUD text
set_banner:
  ldy #15
  lda #0
: sta bbuf,y
  dey
  bpl :-
  lda b_act
  beq @w
  ldx #0
: lda boss_txt,x
  cmp #$FF
  beq @done
  sta bbuf+3,x
  inx
  bne :-
@w:
  ldx #0
: lda wave_txt,x
  cmp #$FF
  beq @dig
  sta bbuf+4,x
  inx
  bne :-
@dig:
  lda wave
  jsr dec2v
  clc
  adc #FONT0
  sta bbuf+10
  txa
  clc
  adc #FONT0
  sta bbuf+9
@done:
  rts

set_over_banner:
  ldy #15
  lda #0
: sta bbuf,y
  dey
  bpl :-
  ldx #0
: lda over_txt,x
  cmp #$FF
  beq :+
  sta bbuf+3,x
  inx
  bne :-
: rts

dec2v:                      ; A = 0..99 -> X=tens A=ones
  ldx #0
: cmp #10
  bcc :+
  sbc #10
  inx
  bne :-
: rts

queue_hud:
  ldy #31
  lda #0
: sta msgbuf,y
  dey
  bpl :-
  ldx #0
: lda hp_txt,x
  cmp #$FF
  beq :+
  sta msgbuf+1,x
  inx
  bne :-
:
  ldx #0
: lda score_txt,x
  cmp #$FF
  beq :+
  sta msgbuf+14,x
  inx
  bne :-
:
  ldx #0
: lda wave_txt,x
  cmp #$FF
  beq :+
  sta msgbuf+25,x
  inx
  bne :-
:
  ; health bar (10 tiles at 3..12)
  ldx #0
  lda hp
@bar:
  cmp #8
  bcc @part
  sbc #8
  pha
  lda bar_tiles+8
  sta msgbuf+3,x
  pla
  jmp @next
@part:
  tay
  lda bar_tiles,y
  sta msgbuf+3,x
  lda #0
@next:
  inx
  cpx #10
  bcc @bar
  ; score digits (4) into 20..23
  jsr dec4
  ; wave digits (2) into 29..30
  lda wave
  jsr dec2v
  clc
  adc #FONT0
  sta msgbuf+30
  txa
  clc
  adc #FONT0
  sta msgbuf+29
  ; queue row 0
  lda #<msgbuf
  sta ptr
  lda #>msgbuf
  sta ptr+1
  lda #32
  sta tmp
  lda #$20
  ldy #$20                 ; row 1 (jsnes does not draw nametable row 0)
  jsr vpush
  rts

; 16-bit value score (lo/hi) -> 4 decimal tiles at msgbuf+20..23
dec4:
  lda score
  sta tmp+0
  lda score+1
  sta tmp+1
  lda #<1000
  sta dv_lo
  lda #>1000
  sta dv_hi
  jsr div16
  clc
  tya
  adc #FONT0
  sta msgbuf+20
  lda #<100
  sta dv_lo
  lda #>100
  sta dv_hi
  jsr div16
  clc
  tya
  adc #FONT0
  sta msgbuf+21
  lda #<10
  sta dv_lo
  lda #>10
  sta dv_hi
  jsr div16
  clc
  tya
  adc #FONT0
  sta msgbuf+22
  lda tmp+0
  clc
  adc #FONT0
  sta msgbuf+23
  rts

div16:                      ; subtract dv from (tmp+0/tmp+1), Y = quotient (0..9)
  ldy #0
@loop:
  lda tmp+1
  cmp dv_hi
  bcc @done
  bne @sub
  lda tmp+0
  cmp dv_lo
  bcc @done
@sub:
  lda tmp+0
  sec
  sbc dv_lo
  sta tmp+0
  lda tmp+1
  sbc dv_hi
  sta tmp+1
  iny
  jmp @loop
@done:
  rts

hp_txt:    .byte "HP",$FF
score_txt: .byte "SCORE",$FF
wave_txt:  .byte "WAVE",$FF
boss_txt:  .byte "BOSS WAVE",$FF
over_txt:  .byte "GAME OVER",$FF

; ------------------------------------------------------------ draw play
draw_play:
  lda mapmode
  beq :+
  jmp draw_map
: jsr oam_clear
  ; reticle (front)
  ldx aim
  lda aim_x,x
  sec
  sbc #3
  sta m_ox
  lda #148
  sta m_oy
  jsr draw_crosshair
  ; muzzle flash
  lda flash_t
  beq :+
  lda #122
  sta m_ox
  lda #180
  sta m_oy
  jsr draw_flash
:
  ; ammo pips
  ldx #0
@ap:
  stx loopd
  lda loopd
  cmp ammo
  bcs @dim
  lda #0
  jmp @pal
@dim:
  lda #3
@pal:
  pha
  ldy loopd
  lda pip_x,y
  sta m_ox
  lda #214
  sta m_oy
  pla
  jsr draw_pip
  ldx loopd
  inx
  cpx #6
  bcc @ap
  lda #0
  sta m_pal               ; pips left m_pal set; reset for boss/enemies
  ; boss
  lda b_act
  beq :+
  lda #112
  sta m_ox
  lda b_y
  sta m_oy
  lda frame
  lsr
  lsr
  and #1
  asl
  tax
  lda boss_meta_tbl,x
  sta ptr
  lda boss_meta_tbl+1,x
  sta ptr+1
  jsr draw_meta
:
  ; enemies: nearest band first so closer demons win sprite priority
  lda #2
  sta loopd
@ed:
  lda #0
  sta loopl
@el:
  ldx loopl
  lda e_act,x
  beq @en
  lda e_depth,x
  cmp loopd
  bne @en
  ; top-left x = centre - width/2
  lda loopd
  asl
  clc
  adc loopd
  clc
  adc loopl
  tax
  lda lane_x,x
  sta tmp+1
  ldy loopd
  lda depth_w,y
  lsr
  sta tmp+0
  lda tmp+1
  sec
  sbc tmp+0
  sta m_ox
  ldy loopd
  lda depth_y,y
  sta m_oy
  ; frame id
  ldx loopl
  lda e_bite,x
  beq @ch
  lda frame
  and #8
  beq @walk
  lda #2
  jmp @fid
@ch:
  lda e_hurt,x
  beq @walk
  lda #2
  jmp @fid
@walk:
  lda frame
  lsr
  lsr
  lsr
  and #1
@fid:
  sta tmp+1
  lda loopd
  asl
  clc
  adc loopd
  clc
  adc tmp+1
  asl
  tax
  lda enemy_meta_tbl,x
  sta ptr
  lda enemy_meta_tbl+1,x
  sta ptr+1
  jsr draw_meta
@en:
  inc loopl
  lda loopl
  cmp #3
  bcc @el
  dec loopd
  bpl @ed
  ; blood droplets
  ldx #5
@p:
  lda fx_t,x
  beq @pn
  stx loopd
  lda fx_x,x
  sec
  sbc #4
  sta m_ox
  lda fx_y,x
  sta m_oy
  jsr draw_blood
  ldx loopd
@pn:
  dex
  bpl @p
  jsr draw_banner
  rts

; ------------------------------------------------------------ automap
draw_map:
  jsr oam_clear
  ; player arrow at the lane you face, bottom of the map
  ldx aim
  lda map_lane_x,x
  sec
  sbc #4
  sta m_ox
  lda #212
  sta m_oy
  lda #MAPYOU
  ldx #0
  jsr map_spr
  ; demons (red dots)
  lda #2
  sta loopd
@em:
  ldx loopd
  lda e_act,x
  beq @en
  lda e_depth,x
  tay
  lda map_depth_y,y
  sta m_oy
  lda map_lane_x,x
  sec
  sbc #4
  sta m_ox
  lda #MAPDOT
  ldx #1
  jsr map_spr
@en:
  dec loopd
  bpl @em
  ; boss (purple dot) tracked by b_y
  lda b_act
  beq @nb
  lda b_y
  clc
  adc #8
  sta m_oy
  lda #124
  sta m_ox
  lda #MAPDOT
  ldx #2
  jsr map_spr
@nb:
  rts

map_spr:                    ; A = tile, X = palette, pos in m_ox/m_oy
  sta m_tile
  stx m_pal
  lda #0
  sta m_face
  sta m_dx
  sta m_dy
  sta m_attr
  jmp emit

draw_over:
  jsr oam_clear
  jsr draw_banner
  rts

draw_banner:
  lda btimer
  bne @go
  lda gstate
  cmp #G_OVER
  bne @no
@go:
  lda #<bbuf
  sta ptr
  lda #>bbuf
  sta ptr+1
  lda #16
  sta tmp
  lda #$20
  ldy #$40                 ; row 2
  jsr vpush
@no:
  rts

; ------------------------------------------------------------ sprites
oam_clear:
  lda #$F8
  ldx #0
: sta $0200,x
  inx
  inx
  inx
  inx
  bne :-
  stx oam_i
  rts

emit:
  ldx oam_i
  cpx #252
  bcs @skip
  lda m_attr
  ora m_pal
  ldy m_face
  beq :+
  eor #$40
  pha
  lda m_dx
  eor #$FF
  sec
  sbc #7
  sta m_dx
  pla
: sta $0202,x
  lda m_dx
  bmi @neg
  clc
  adc m_ox
  bcs @skip
  bcc @x
@neg:
  clc
  adc m_ox
  bcc @skip
@x:
  sta $0203,x
  lda m_oy
  clc
  adc m_dy
  sta $0200,x
  lda m_tile
  sta $0201,x
  txa
  clc
  adc #4
  sta oam_i
@skip:
  rts

draw_meta:                  ; (ptr) -> y,tile,attr,x ... $80
  ldy #0
: lda (ptr),y
  cmp #$80
  beq :+
  sta m_dy
  iny
  lda (ptr),y
  sta m_tile
  iny
  lda (ptr),y
  sta m_attr
  iny
  lda (ptr),y
  sta m_dx
  iny
  sty tmp+2
  jsr emit
  ldy tmp+2
  bne :-
: rts

draw_crosshair:
  lda #<crosshair
  sta ptr
  lda #>crosshair
  sta ptr+1
  lda #0
  sta m_face
  sta m_pal
  jmp draw_meta
draw_flash:
  lda #<flash_meta
  sta ptr
  lda #>flash_meta
  sta ptr+1
  lda #0
  sta m_face
  sta m_pal
  jmp draw_meta
draw_blood:                 ; X = fx index
  lda fx_t,x
  cmp #8
  bcc @dry
  lda #BLOOD0
  bne :+
@dry:
  lda #BLOOD1
: sta m_tile
  lda #1
  sta m_pal
  lda #0
  sta m_face
  sta m_dx
  sta m_dy
  sta m_attr
  jmp emit

draw_pip:                   ; A = palette (0 full / 3 empty); pos in m_ox/m_oy
  sta m_pal
  lda #0
  sta m_face
  sta m_dx
  sta m_dy
  sta m_attr
  lda #PIP
  sta m_tile
  jmp emit

pip_x: .byte 98,108,118,128,138,148

.include "sound.s"
.include "data.inc"

.segment "VECTORS"
  .word nmi, reset, irq
