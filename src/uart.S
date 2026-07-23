#define __SFR_OFFSET 0x00
#include "avr/io.h"

.global uart_init
.global transmit_data
.global transmit_string_sram
.global transmit_string_flash
.global transmit_number
.global print_newline
.global print_space

uart_init:
    clr r16
    sts UCSR0A, r16

    ;set baud rate
    sts UBRR0H, r16
    ldi r16, 103
    sts UBRR0L, r16

    ;enable TX
    ldi r16, (1 << TXEN0)
    sts UCSR0B, r16

    ;mode: 8-bit data, 1 stop bit, No Parity
    ldi r16, (1 << UCSZ01) | (1 << UCSZ00)
    sts UCSR0C, r16
    ret

transmit_data:
    lds r16, UCSR0A
    sbrs r16, UDRE0
    rjmp transmit_data
    sts UDR0, r24
    ret

; transmit data from SRAM (2KB)
transmit_string_sram:
    mov r30, r24
    mov r31, r25
pointer_sram:
    ld r24, Z+
    cpi r24, 0
    breq done_sram
    call transmit_data
    rjmp pointer_sram
done_sram:
    ret

; transmit data from flash (32KB)
transmit_string_flash:
    mov r30, r24
    mov r31, r25
pointer_flash:
    lpm r24, Z+
    cpi r24, 0
    breq done_flash
    call transmit_data
    rjmp pointer_flash
done_flash:
    ret

transmit_number:
    sbrc r25, 7
    rcall if_negative
    clr r17             ; equivalent to declaring counter == 0
loop_extract:
    ldi r22, 10
    ldi r23, 0

    call __divmodhi4    ; r25:r24 / r23:r22 = q = r23:r22 r = r25:r24
    ; convert the remainder to ascii char to attain the digit
    subi r24, -'0'      ; r24 - -'0' = r24 + '0'
    push r24
    inc r17

    mov r24, r22
    mov r25, r23
    ; compare with 0
    cp r24, r1          ; r1 = 0 by default
    cpc r25, r1
    brne loop_extract
loop_print:
    pop r24
    call transmit_data
    dec r17
    cp r17, 0 
    brne loop_print
    ret

if_negative:
    ; transmitting char '-'
    push r24
    push r25
    ldi r24, '-'
    call transmit_data
    pop r25
    pop r24
    
    ; converting 2s complemented negative binary to positive binary
    neg 25
    neg 24
    sbc r25, r1         ; r1 by default stores number 0
    ret

print_newline:
    ldi r24, 13         ; '\r'
    call transmit_data
    ldi r24, 10         ; '\n'
    call transmit_data
    ret

print_space:
    ldi r24, 32
    call transmit_data
    ret