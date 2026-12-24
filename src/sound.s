; Copyright (C) 2026 fcdoom001 team. GPL-3.0-only.
; 2A03 only: pulse 1 (drone), pulse 2 (sfx), triangle (bass), noise (hits). No expansion audio.
.segment "CODE"
sound_init:
  lda #$0F
  sta $4015
  lda #$08
  sta $4001
  sta $4005
  lda #$30
  sta $4000
  sta $4004
  sta $400C
  rts

music_start:            ; A = 0 off, 1 title drone, 2 battle drone
  sta mus_on
  lda #0
  sta mus_step
  sta mus_t
  rts
music_stop:
  lda #0
  sta mus_on
  lda #$30
  sta $4000
  lda #$80
  sta $4008
  rts

; A = 1 fire, 2 enemy died, 3 player hurt, 4 wave banner
sfx:
  sta sfx_p
  cmp #1
  bne :+
  lda #6
  sta sfx_pt
  rts
: cmp #2
  bne :+
  lda #10
  sta sfx_pt
  rts
: cmp #3
  bne :+
  lda #16
  sta sfx_pt
  rts
: lda #24
  sta sfx_pt
  rts

sound_tick:
  ; ---------------- pulse-2 sound effects
  lda sfx_pt
  beq @music
  dec sfx_pt
  bne @wave
  lda #$30                ; silence pulse 2
  sta $4004
  jmp @music
@wave:
  lda sfx_p
  cmp #1
  bne :+
  lda sfx_pt              ; zap: falling pitch
  asl
  asl
  asl
  clc
  adc sfx_pt
  adc #$30
  jmp @p2
: cmp #2
  bne :+
  lda #$A8
  jmp @p2
: cmp #3
  bne :+
  lda #$48
  jmp @p2
: lda sfx_pt              ; wave: rising
  asl
  asl
  clc
  adc #$40
@p2:
  sta $4006
  lda #0
  sta $4007
  lda #$BA
  sta $4004
  jmp @music
  ; ---------------- music
@music:
  lda mus_on
  beq @done
  lda mus_t
  beq @step
  dec mus_t
  jmp @done
@step:
  lda #$09
  sta mus_t
  ldx mus_step
  inx
  cpx #32
  bcc :+
  ldx #0
: stx mus_step
  lda mus_on
  cmp #2
  bne @title
  lda drone_b,x
  beq @bass
  tay
  lda per_lo,y
  sta $4002
  lda per_hi,y
  sta $4003
  lda #$84
  sta $4000
  jmp @bass
@title:
  lda drone_t,x
  beq @bass
  tay
  lda per_lo,y
  sta $4002
  lda per_hi,y
  sta $4003
  lda #$80
  sta $4000
@bass:
  cpx #0
  bne @bassnote
  lda #$30
  sta $4008
  lda #<570
  sta $400A
  lda #>570
  sta $400B
  jmp @done
@bassnote:
  cpx #16
  bne @done
  lda #$30
  sta $4008
  lda #<380
  sta $400A
  lda #>380
  sta $400B
@done:
  rts

per_lo:  .byte 0, <761, <718, <570, <507, <479, <380, <358, <284, <253, <239, <189, <179
per_hi:  .byte 8, >761, >718, >570, >507, >479, >380, >358, >284, >253, >239, >189, >179
drone_t: .byte 1,0,1,0, 3,0,1,0, 1,0,1,0, 5,0,3,0, 1,0,1,0, 3,0,1,0, 5,0,4,0, 3,0,0,0
drone_b: .byte 1,0,0,1, 1,0,0,1, 3,0,0,3, 3,0,2,0, 1,0,0,1, 1,0,0,1, 3,0,4,0, 2,0,1,0
