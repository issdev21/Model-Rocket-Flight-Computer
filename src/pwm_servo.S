#define __SFR_OFFSET 0x00
#include "avr/io.h"

.global servo_init
.global servo_set_x
.global servo_set_y
.global servo_center

servo_init:
    sbi DDRB, 1         ; output servo x
    sbi DDRB, 2         ; output servo y

    ; COM1A1 & COM1B1 = Clear OC1x on Compare Match (Set output to low)
    ; so when timer is 0, it goes high, when it hits OC1x within the range of ICR1, it goes low
    ldi r16, (1 << COM1A1) | (1 << COM1B1) | (1 << WGM11)       
    sts TCCR1A, r16
    ; WGM11, 12, 13 = Fast PWM with ICR1 as top ceiling
    ; CS11 = clk / 8 (From prescaler)
    ldi r16, (1 << WGM13) | (1 << WGM12) | (1 << CS11)
    sts TCCR1B, r16

    ; setting the ceiling of the timer to 40000 to get 20ms (50hz) window for servo
    ldi r17, hi8(39999)
    sts ICR1H, r17
    ldi r17, lo8(39999)
    sts ICR1L, r17

    ; set the pulse within 20ms window to 1.5ms long
    ldi r18, hi8(3000)
    sts OCR1AH, r18
    ldi r18, lo8(3000)
    sts OCR1AL, r18
    ldi r18, hi8(3000)
    sts OCR1BH, r18
    ldi r18, lo8(3000)
    sts OCR1BL, r18
    ret

servo_set_x:
    sts OCR1AH, r25
    sts OCR1AL, r24
    ret

servo_set_y:
    sts OCR1BH, r25
    sts OCR1BL, r24
    ret

servo_center:
    ldi r16, hi8(3000)
    sts OCR1AH, r16
    ldi r16, lo8(3000)
    sts OCR1AL, r16
    ldi r16, hi8(3000)
    sts OCR1BH, r16
    ldi r16, lo8(3000)
    sts OCR1BL, r16
    ret