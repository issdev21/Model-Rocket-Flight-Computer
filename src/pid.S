#define __SFR_OFFSET 0x00
#include "avr/io.h"

; pid gain constants
.equ KP, 3
.equ KI, 1
.equ KD, 5
.equ INTEGRAL_LIMIT, 200

.section .bss

prev_error: .space 2
integral:   .space 2

.section .text

.global pid_compute
.global pid_reset

; input:  r24:r25 = current_gyro_angle (int16_t)
; output: r24:r25 = pid output (int16_t)
pid_compute:
    ; save callee-saved registers used for intermediate values
    push r14
    push r15
    push r12
    push r13
    push r10
    push r11

    ; error = 0 - current_gyro_angle
    ; move angle to r22:r23
    mov r22, r24
    mov r23, r25
    clr r24
    clr r25
    sub r24, r22
    sbc r25, r23
    ; error is now in r24:r25

    ; save error to callee-saved regs
    mov r14, r24
    mov r15, r25

    ; p_term = error * Kp
    ldi r22, KP
    clr r23
    call __mulhi3
    
    ; p_term is in r24:r25, save it
    mov r12, r24
    mov r13, r25

    ; integral += error
    lds r24, integral
    lds r25, integral + 1
    add r24, r14
    adc r25, r15

    ; clamp integral to +INTEGRAL_LIMIT (200)
    ldi r22, lo8(INTEGRAL_LIMIT)
    ldi r23, hi8(INTEGRAL_LIMIT)
    cp r24, r22
    cpc r25, r23
    brlt no_upper_clamp
    ; integral > 200, clamp it
    mov r24, r22
    mov r25, r23
no_upper_clamp:
    ; clamp integral to -INTEGRAL_LIMIT (-200 = 0xFF38)
    ldi r22, lo8(-INTEGRAL_LIMIT)
    ldi r23, hi8(-INTEGRAL_LIMIT)
    cp r22, r24
    cpc r23, r25
    brlt no_lower_clamp
    ; integral < -200, clamp it
    mov r24, r22
    mov r25, r23
no_lower_clamp:
    ; store clamped integral back to ram
    sts integral, r24
    sts integral + 1, r25
    ; zero-crossing detection
    ; xor high bytes of error and prev_error
    ; if bit 7 is set, signs differ -> reset integral
    lds r22, prev_error + 1
    mov r23, r15
    eor r23, r22
    sbrs r23, 7
    rjmp no_zero_cross
    ; signs differ, reset integral
    clr r22
    sts integral, r22
    sts integral + 1, r22
    ; reload integral to r24:r25 since we just zeroed it
    clr r24
    clr r25
no_zero_cross:
    ; i_term = integral * Ki
    ; integral is in r24:r25
    ldi r22, KI
    clr r23
    call __mulhi3
    ; i_term is in r24:r25, save it
    mov r10, r24
    mov r11, r25

    ; d_term = (error - prev_error) * Kd
    lds r22, prev_error
    lds r23, prev_error + 1
    ; derivative = error - prev_error
    mov r24, r14
    mov r25, r15
    sub r24, r22
    sbc r25, r23
    ; multiply by Kd
    ldi r22, KD
    clr r23
    call __mulhi3
    ; d_term is in r24:r25

    ; output = p_term + i_term + d_term
    add r24, r10
    adc r25, r11
    add r24, r12
    adc r25, r13

    ; save current error as prev_error for next call
    sts prev_error, r14
    sts prev_error + 1, r15

    ; restore callee-saved registers in reverse order
    pop r11
    pop r10
    pop r13
    pop r12
    pop r15
    pop r14
    ret

; reset pid state (call when transitioning flight states)
pid_reset:
    clr r16
    sts prev_error, r16
    sts prev_error + 1, r16
    sts integral, r16
    sts integral + 1, r16
    ret

.global __mulhi3

__mulhi3:
    push r16
    push r17
    mul r24, r22
    mov r16, r0
    mov r17, r1
    mul r25, r22
    add r17, r0
    mul r24, r23
    add r17, r0
    mov r24, r16
    mov r25, r17
    clr r1
    pop r17
    pop r16
    ret
