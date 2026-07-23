#define __SFR_OFFSET 0x00
#include "avr/io.h"

.section .rodata

CONST_44330: .float 44330.0
CONST_1_0:   .float 1.0
CONST_EXP:   .float 0.190285

.section .bss

baseline_pressure: .space 4
current_altitude:  .space 4

.section .text

.global altitude_init
.global calculate_altitude
.global current_altitude

; input:  r22:r25 = ground pressure (int32_t from bmp180)
; stores the float baseline pressure to ram
altitude_init:
    call __floatsisf            ; convert int32 to float, result in r22:r25
    sts baseline_pressure, r22
    sts baseline_pressure + 1, r23
    sts baseline_pressure + 2, r24
    sts baseline_pressure + 3, r25
    ret

; input:  r22:r25 = true pressure (int32_t)
; output: r22:r25 = altitude in meters (float), also stored in current_altitude
calculate_altitude:
    ; sub-step A: convert int32 pressure to float
    call __floatsisf            ; r22:r25 = P as float

    ; sub-step B: P / P0 (baseline_pressure)
    ; P is already in r22:r25 (first argument)
    ; load P0 from ram into r18:r21 (second argument)
    lds r18, baseline_pressure
    lds r19, baseline_pressure + 1
    lds r20, baseline_pressure + 2
    lds r21, baseline_pressure + 3
    call __divsf3               ; r22:r25 = P / P0 (ratio)

    ; pow(ratio, 0.190285)
    ; ratio is in r22:23:r24:r25 (first argument)
    ; load exponent constant from flash into r18:r21 (second argument)
    ldi r30, lo8(CONST_EXP)
    ldi r31, hi8(CONST_EXP)
    lpm r18, Z+
    lpm r19, Z+
    lpm r20, Z+
    lpm r21, Z+
    call pow                    ; r22:r25 = pow(ratio, 0.190285)

    ; 1.0 - pow_result
    ; move pow result to r18:r21 (second argument)
    mov r18, r22
    mov r19, r23
    mov r20, r24
    mov r21, r25
    ; load 1.0 from flash into r22:r25 (first argument)
    ldi r30, lo8(CONST_1_0)
    ldi r31, hi8(CONST_1_0)
    lpm r22, Z+
    lpm r23, Z+
    lpm r24, Z+
    lpm r25, Z+
    call __subsf3               ; r22:r25 = 1.0 - pow_result

    ; sub-step E: 44330.0 * (1.0 - pow_result)
    ; move subtraction result to r18:r21 (second argument)
    mov r18, r22
    mov r19, r23
    mov r20, r24
    mov r21, r25
    ; load 44330.0 from flash into r22:r25 (first argument)
    ldi r30, lo8(CONST_44330)
    ldi r31, hi8(CONST_44330)
    lpm r22, Z+
    lpm r23, Z+
    lpm r24, Z+
    lpm r25, Z+
    call __mulsf3               ; r22:r25 = altitude in meters

    ; store altitude to ram
    sts current_altitude, r22
    sts current_altitude + 1, r23
    sts current_altitude + 2, r24
    sts current_altitude + 3, r25
    ret
