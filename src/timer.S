#define __SFR_OFFSET 0x00
#include "avr/io.h"

.global timer_init
.global __vector_14
.global get_millis

.section .bss
    .global millis_counter
millis_counter: 
    .space 4                              ; allocate 4 slots in memory

.section .text

timer_init:
    clr r16
    out TCNT0, r16                        ; timer starts from 0
    ldi r16, (1 << WGM01)                 ; CTC mode
    out TCCR0A, r16
    ldi r16, (1 << CS01) | (1 << CS00)    ; prescaler 64
    out TCCR0B, r16
    ldi r16, 249                          ; set threshold to 249 for 1ms
    out OCR0A, r16
    ldi r16, (1 << OCIE0A)
    sts TIMSK0, r16                       ; trigger interupt when the timer's current value matches with OCR0A
    sei
    ret

__vector_14:
    push r24
    in r24, SREG
    push r24

    ; count the number of 1ms passes and save it
    ; increment byte 0 of millis_counter(4 bytes)
    lds r24, millis_counter
    subi r24, 255                         ; 255 = 0b11111111 = -1 (2s complement)  
                                          ; r24 - (-1) = r24 + 1
                                          ; inc is not used because it does not set the carry flag
                                          ; the carry is the bit we took from the higher byte
                                          ; that carry flag is used to subtract the higher byte
                                          ; because we took it for the low byte calculation as the 9th bit
    sts millis_counter, r24

    ; increment byte 1 of millis_counter
    lds r24, millis_counter + 1
    sbci r24, 255                         ; r24 - (-1) - carry = r24 + 1 - carry
    sts millis_counter + 1, r24

    ; increment byte 2 of millis_counter
    lds r24, millis_counter + 2
    sbci r24, 255                           
    sts millis_counter + 2, r24

    ; increment byte 3 of millis_counter
    lds r24, millis_counter + 3
    sbci r24, 255                          
    sts millis_counter + 3, r24

    pop r24
    out SREG, r24
    pop r24
    reti

get_millis:
    cli                                   ; turns off global interrupt for reading the value of millis_counter
    lds r22, millis_counter
    lds r23, millis_counter + 1
    lds r24, millis_counter + 2
    lds r25, millis_counter + 3
    sei                                   ; turns back on the global interrupt
    ret
    














