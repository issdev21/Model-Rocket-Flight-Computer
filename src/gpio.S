#define __SFR_OFFSET 0x00
#include "avr/io.h"

.global gpio_init
.global led_idle_on
.global led_idle_off
.global led_flight_on
.global led_flight_off
.global led_descent_on
.global led_descent_off
.global led_chute_on
.global led_chute_off
.global buzzer_on
.global buzzer_off
.global all_off

gpio_init:
    sbi DDRD, 2
    sbi DDRD, 3
    sbi DDRD, 4
    sbi DDRD, 5
    sbi DDRD, 6
    ret

led_idle_on:
    sbi PORTD, 2
    ret

led_idle_off:
    cbi PORTD, 2
    ret

led_flight_on:
    sbi PORTD, 3
    ret

led_flight_off:
    cbi PORTD, 3
    ret

led_descent_on:
    sbi PORTD, 4
    ret

led_descent_off:
    cbi PORTD, 4
    ret

led_chute_on:
    sbi PORTD, 5
    ret

led_chute_off:
    cbi PORTD, 5
    ret

buzzer_on:
    sbi PORTD, 6
    ret

buzzer_off:
    cbi PORTD, 6
    ret

all_off:
    in r16, PORTD
    andi r16, 0b10000011
    out PORTD, r16
    ret