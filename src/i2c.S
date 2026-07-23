#define __SFR_OFFSET 0x00
#include "avr/io.h"

.global i2c_init
.global i2c_start
.global i2c_stop
.global i2c_write
.global i2c_read_ack
.global i2c_read_nack

i2c_init:
    ldi r16, 0
    sts TWSR, r16       ; set prescaler to 1
    ldi r16, 72
    sts TWBR, r16       ; set bit rate to 72
    ret

i2c_start:
    ldi r16, (1 << TWINT) | (1 << TWSTA) | (1 << TWEN)
    sts TWCR, r16
wait:
    lds r16, TWCR
    sbrs r16, TWINT
    rjmp wait
    ret

i2c_stop:
    ldi r16, (1 << TWINT) | (1 << TWSTO) | (1 << TWEN)
    sts TWCR, r16
wait_stop:
    lds r16, TWCR
    sbrc r16, TWSTO
    rjmp wait_stop
    ret

i2c_write:
    sts TWDR, r24
    ldi r16, (1 << TWINT) | (1 << TWEN)
    sts TWCR, r16
loop:
    lds r16, TWCR
    sbrs r16, TWINT
    rjmp loop
    ret

i2c_read_ack:
    ldi r16, (1 << TWINT) | (1 << TWEA) | (1 << TWEN)
    sts TWCR, r16
wait_loop:
    lds r16, TWCR
    sbrs r16, TWINT
    rjmp wait_loop
    lds r24, TWDR
    ret

i2c_read_nack:
    ldi r16, (1 << TWINT) | (1 << TWEN)
    sts TWCR, r16
wait_loop1:
    lds r16, TWCR
    sbrs r16, TWINT
    rjmp wait_loop1
    lds r24, TWDR
    ret