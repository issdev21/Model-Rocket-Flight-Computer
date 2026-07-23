#define __SFR_OFFSET 0x00
#include "avr/io.h"

.section .bss

cal_ac1: .space 2
cal_ac2: .space 2
cal_ac3: .space 2
cal_ac4: .space 2
cal_ac5: .space 2
cal_ac6: .space 2
cal_b1: .space 2
cal_b2: .space 2
cal_mb: .space 2
cal_mc: .space 2
cal_md: .space 2

raw_temp: .space 2
raw_pressure: .space 2

b5: .space 4
b6: .space 4
x1: .space 4
x2: .space 4
x3: .space 4
b3: .space 4
b4: .space 4
b7: .space 4
p: .space 4

.section .text

.global bmp180_read_16bit
.global bmp180_init
.global bmp180_start_temp
.global bmp180_read_raw_temp
.global bmp180_start_pressure
.global bmp180_read_raw_pressure
.global bmp_compute_pressure

bmp180_read_16bit:
    push r24                    ; address of register inside bmp180 you want to read the data from

    call i2c_start
    ldi r24, 0b11101110         ; bmp180 write address
                                ; tells bmp180 to wait for instruction (I want to write something)
    call i2c_write              ; actually tells it

    pop r24                     ; tells bmp180 to point to register of address given in r24
    call i2c_write              ; actually tells it

    call i2c_start
    ldi r24, 0b11101111         ; bpm180 read address
                                ; to read from register of address given in r24 inside bmp180
    call i2c_write              ; actually tells it

    call i2c_read_ack           ; read the value and tell to continue sending the next byte
                                ; read the first byte (MSB) and send ACK
    mov r25, r24

    call i2c_read_nack          ; read the second byte (LSB) and send NACK (stop reading)

    ; now the data is in r25:r24
    call i2c_stop
    ret
    
bmp180_init:
    ldi r24, 0xAA               ; the address where ac1 lives according to datasheet
    call bmp180_read_16bit
    sts cal_ac1, r24
    sts cal_ac1 + 1, r25

    ldi r24, 0xAC               ; the address where ac2 lives according to datasheet
    call bmp180_read_16bit
    sts cal_ac2, r24
    sts cal_ac2 + 1, r25 

    ldi r24, 0xAE               ; the address where ac3 lives according to datasheet
    call bmp180_read_16bit
    sts cal_ac3, r24
    sts cal_ac3 + 1, r25 

    ldi r24, 0xB0               ; the address where ac4 lives according to datasheet
    call bmp180_read_16bit
    sts cal_ac4, r24
    sts cal_ac4 + 1, r25 

    ldi r24, 0xB2               ; the address where ac5 lives according to datasheet
    call bmp180_read_16bit
    sts cal_ac5, r24
    sts cal_ac5 + 1, r25 

    ldi r24, 0xB4               ; the address where ac6 lives according to datasheet
    call bmp180_read_16bit
    sts cal_ac6, r24
    sts cal_ac6 + 1, r25 

    ldi r24, 0xB6               ; the address where b1 lives according to datasheet
    call bmp180_read_16bit
    sts cal_b1, r24
    sts cal_b1 + 1, r25

    ldi r24, 0xB8               ; the address where b2 lives according to datasheet
    call bmp180_read_16bit
    sts cal_b2, r24
    sts cal_b2 + 1, r25

    ldi r24, 0xBA               ; the address where mb lives according to datasheet
    call bmp180_read_16bit
    sts cal_mb, r24
    sts cal_mb + 1, r25

    ldi r24, 0xBC               ; the address where mc lives according to datasheet
    call bmp180_read_16bit
    sts cal_mc, r24
    sts cal_mc + 1, r25

    ldi r24, 0xBE               ; the address where md lives according to datasheet
    call bmp180_read_16bit
    sts cal_md, r24
    sts cal_md + 1, r25
    ret

bmp180_start_temp:
    call i2c_start
    ldi r24, 0xEE               ; bmp180 write address in hex
    call i2c_write
    ldi r24, 0xF4               ; bmp180 control register address
    call i2c_write
    ldi r24, 0x2E               ; command for measuring the temperature 
    call i2c_write
    call i2c_stop
    ret

bmp180_read_raw_temp:
    ldi r24, 0xF6               ; high byte of measurement result
    call bmp180_read_16bit
    sts raw_temp, r24
    sts raw_temp + 1, r25
    ret

bmp180_start_pressure:
    call i2c_start
    ldi r24, 0xEE               ; bmp180 write address in hex
    call i2c_write
    ldi r24, 0xF4               ; bmp180 control register address
    call i2c_write
    ldi r24, 0x34               ; command for measuring the pressure 
    call i2c_write
    call i2c_stop
    ret

bmp180_read_raw_pressure:
    ldi r24, 0xF6               ; high byte of measurement result
    call bmp180_read_16bit
    sts raw_pressure, r24
    sts raw_pressure + 1, r25
    ret

.global extend_16_to_32
extend_16_to_32:
    ; extend 16 bit to 32 bit
    mov r23, r25
    mov r22, r24
    clr r24
    clr r25

    sbrc r23, 7                 ; skip if bit 7 of r25 is clear (positive)
    com r24                     ; complement to make it negative
    sbrc r23, 7
    com r25
    ret

; arithmetic shift right (signed 32-bit in r22:r23:r24:r25)
shift_right_arithmetic:
    tst r18                     ; shift count in r18
    breq sr_done
sra_loop:
    asr r25
    ror r24
    ror r23
    ror r22
    dec r18
    brne sra_loop
sr_done:
    ret

; logical shift right (unsigned 32-bit in r22:r23:r24:r25)
shift_right_logical:
    tst r18                     ; shift count in r18
    breq srl_done
srl_loop:
    lsr r25
    ror r24
    ror r23
    ror r22
    dec r18
    brne srl_loop
srl_done:
    ret

bmp_compute_pressure:
    ; 1. calculate the true temperature (b5)

    ; load ut (raw_temp) and zero-extend to 32-bit
    lds r22, raw_temp
    lds r23, raw_temp + 1
    clr r24
    clr r25
    
    ; load cal_ac6 (unsigned 16-bit) into r18:r19:r20:r21
    lds r18, cal_ac6
    lds r19, cal_ac6 + 1
    clr r20                     
    clr r21                     ; zero-extend (unsigned)

    ; compute x1 = ((ut - cal_ac6) * ac5) >> 15
    ; r22:r23:r24:r25 - r18:r19:r20:r21 = r22:r23:r24:r25 (ut - cal_ac6)
    call __subsi3
    
    ; load cal_ac5 into r18:r19:r20:r21 (unsigned)
    lds r18, cal_ac5
    lds r19, cal_ac5 + 1
    clr r20
    clr r21

    ; r22:r23:r24:r25 * r18:r19:r20:r21 = r22:r23:r24:r25 ((ut - cal_ac6) * cal_ac5)
    call __mulsi3               ; r22:r23:r24:r25 = ((ut - ac6) * ac5)

    ; x1 = ((ut - ac6) * ac5) >> 15
    ldi r18, 15
    call shift_right_arithmetic
    
    ; save x1
    sts x1, r22
    sts x1+1, r23
    sts x1+2, r24
    sts x1+3, r25

    ; x2 = (mc << 11) / (x1 + md)
    ; first, mc << 11 mathematically same as mc * 2048
    lds r24, cal_mc
    lds r25, cal_mc+1
    call extend_16_to_32        ; r22:r23:r24:r25 = mc
    
    ldi r18, lo8(2048)
    ldi r19, hi8(2048)
    clr r20
    clr r21
    call __mulsi3               ; r22:r23:r24:r25 = (mc << 11)
    
    ; push (mc << 11) onto stack to save it temporarily for division
    push r22
    push r23
    push r24
    push r25
    
    ; now calculate (x1 + md)
    lds r24, cal_md
    lds r25, cal_md+1
    call extend_16_to_32        ; r22:r23:r24:r25 = md
    
    ; move md to r18:r21 for __addsi3
    mov r18, r22
    mov r19, r23
    mov r20, r24
    mov r21, r25
    
    ; load x1 into r22:r25
    lds r22, x1
    lds r23, x1+1
    lds r24, x1+2
    lds r25, x1+3
    call __addsi3               ; r22:r23:r24:r25 = (x1 + md)
    
    ; move (x1 + md) to r18:r19:r20:r21 (this is the divisor)
    mov r18, r22
    mov r19, r23
    mov r20, r24
    mov r21, r25
    
    ; pop (mc << 11) back into r22:r23:r24:r25 (this is the dividend)
    pop r25
    pop r24
    pop r23
    pop r22
    
    call __divsi3               ; r22:r23:r24:r25 = x2
    
    ; save x2
    sts x2, r22
    sts x2+1, r23
    sts x2+2, r24
    sts x2+3, r25

    ; b5 = x1 + x2
    lds r18, x1
    lds r19, x1+1
    lds r20, x1+2
    lds r21, x1+3
    call __addsi3               ; r22:r23:r24:r25 = b5
    
    sts b5, r22
    sts b5 + 1, r23
    sts b5 + 2, r24
    sts b5 + 3, r25

    ; 2. true pressure compansator (b3(offset), b4(pressure sensitivity))
    
    ; b6 = b5 - 4000
    lds r22, b5
    lds r23, b5+1
    lds r24, b5+2
    lds r25, b5+3          ; r22:r25 = b5
    
    ldi r18, lo8(4000)
    ldi r19, hi8(4000)
    clr r20
    clr r21                ; r18:r21 = 4000
    
    call __subsi3          ; r22:r25 = b5 - 4000
    
    sts b6, r22
    sts b6+1, r23
    sts b6+2, r24
    sts b6+3, r25          ; save b6

    ; x1 = (b2 * ((b6 * b6) >> 12)) >> 11
    ; first do b6 * b6
    ; b6 is already in r22:r23:r24:r25
    ; need a copy of b6 in r18:r19:r20:r21
    mov r18, r22
    mov r19, r23
    mov r20, r24
    mov r21, r25
    call __mulsi3          ; r22:r23:r24:r25 = (b6 * b6)
    
    ; >> 12
    ldi r18, 12
    call shift_right_arithmetic ; r22:r25 = ((b6 * b6) >> 12)
    
    ; * b2
    ; move result to r18:r21
    mov r18, r22
    mov r19, r23
    mov r20, r24
    mov r21, r25
    
    ; load b2 into r24:r25 and extend
    lds r24, cal_b2
    lds r25, cal_b2 + 1
    call extend_16_to_32   ; r22:r25 = b2
    
    call __mulsi3          ; r22:r23:r24:r25 = b2 * ((b6 * b6) >> 12)
    
    ; >> 11
    ldi r18, 11
    call shift_right_arithmetic
    
    ; save x1
    sts x1, r22
    sts x1+1, r23
    sts x1+2, r24
    sts x1+3, r25

    ; x2 = (ac2 * b6) >> 11
    lds r24, cal_ac2
    lds r25, cal_ac2+1
    call extend_16_to_32   ; r22:r25 = ac2
    
    ; move ac2 to r18:r21
    mov r18, r22
    mov r19, r23
    mov r20, r24
    mov r21, r25
    
    ; load b6 to r22:r25
    lds r22, b6
    lds r23, b6+1
    lds r24, b6+2
    lds r25, b6+3
    
    call __mulsi3          ; r22:r25 = (ac2 * b6)
    
    ; >> 11
    ldi r18, 11
    call shift_right_arithmetic
    
    ; save x2
    sts x2, r22
    sts x2+1, r23
    sts x2+2, r24
    sts x2+3, r25

    ; x3 = x1 + x2
    ; move x2 to r18:r21
    mov r18, r22
    mov r19, r23
    mov r20, r24
    mov r21, r25
    
    ; load x1 to r22:r25
    lds r22, x1
    lds r23, x1+1
    lds r24, x1+2
    lds r25, x1+3
    
    call __addsi3          ; r22:r25 = x1 + x2
    
    ; save x3
    sts x3, r22
    sts x3+1, r23
    sts x3+2, r24
    sts x3+3, r25

    ; b3 = (((((int32_t)ac1) * 4 + x3) << 0) + 2) >> 2
    ; first: ac1 * 4
    lds r24, cal_ac1
    lds r25, cal_ac1+1
    call extend_16_to_32   ; r22:r25 = ac1
    
    ldi r18, 4
    ldi r19, 0
    clr r20
    clr r21
    call __mulsi3          ; r22:r25 = ac1 * 4
    
    ; + x3
    ; move ac1*4 to r18:r21
    mov r18, r22
    mov r19, r23
    mov r20, r24
    mov r21, r25
    
    lds r22, x3
    lds r23, x3+1
    lds r24, x3+2
    lds r25, x3+3
    
    call __addsi3          ; r22:r25 = (ac1 * 4) + x3
    
    ; << 0 does nothing, so skip it.
    ; + 2
    ldi r18, 2
    ldi r19, 0
    clr r20
    clr r21
    call __addsi3          ; r22:r25 = (... + 2)
    
    ; >> 2
    ldi r18, 2
    call shift_right_arithmetic
    
    ; save b3
    sts b3, r22
    sts b3+1, r23
    sts b3+2, r24
    sts b3+3, r25

    ; x1 = (ac3 * b6) >> 13
    lds r24, cal_ac3
    lds r25, cal_ac3+1
    call extend_16_to_32   ; r22:r25 = ac3
    
    ; move ac3 to r18:r21
    mov r18, r22
    mov r19, r23
    mov r20, r24
    mov r21, r25
    
    lds r22, b6
    lds r23, b6+1
    lds r24, b6+2
    lds r25, b6+3
    
    call __mulsi3          ; r22:r25 = ac3 * b6
    
    ldi r18, 13
    call shift_right_arithmetic
    
    sts x1, r22
    sts x1+1, r23
    sts x1+2, r24
    sts x1+3, r25

    ; x2 = (b1 * ((b6 * b6) >> 12)) >> 16
    ; first (b6 * b6)
    lds r22, b6
    lds r23, b6+1
    lds r24, b6+2
    lds r25, b6+3
    mov r18, r22
    mov r19, r23
    mov r20, r24
    mov r21, r25
    call __mulsi3
    
    ldi r18, 12
    call shift_right_arithmetic
    
    ; * b1
    mov r18, r22
    mov r19, r23
    mov r20, r24
    mov r21, r25
    
    lds r24, cal_b1
    lds r25, cal_b1+1
    call extend_16_to_32
    
    call __mulsi3
    
    ; >> 16 (just discard r22, r23 and sign extend r24:r25)
    call extend_16_to_32
    
    sts x2, r22
    sts x2+1, r23
    sts x2+2, r24
    sts x2+3, r25

    ; x3 = ((x1 + x2) + 2) >> 2
    ; x1 + x2
    mov r18, r22
    mov r19, r23
    mov r20, r24
    mov r21, r25
    
    lds r22, x1
    lds r23, x1+1
    lds r24, x1+2
    lds r25, x1+3
    
    call __addsi3
    
    ; + 2
    ldi r18, 2
    ldi r19, 0
    clr r20
    clr r21
    call __addsi3
    
    ; >> 2
    ldi r18, 2
    call shift_right_arithmetic
    
    sts x3, r22
    sts x3+1, r23
    sts x3+2, r24
    sts x3+3, r25

    ; b4 = (ac4 * (uint32_t)(x3 + 32768)) >> 15
    ; x3 + 32768
    ldi r18, lo8(32768)
    ldi r19, hi8(32768)
    clr r20
    clr r21
    call __addsi3
    
    ; * ac4 (ac4 is unsigned)
    mov r18, r22
    mov r19, r23
    mov r20, r24
    mov r21, r25
    
    lds r22, cal_ac4
    lds r23, cal_ac4+1
    clr r24
    clr r25
    
    call __mulsi3
    
    ; x1 = ((ut - ac6) * ac5) >> 15
    ; that operation is equal to x1 = ((ut - ac6) * ac5) << 1 
    ; and chopping off the 2 lowest byte and have byte 3 and byte 2 equal to 0.
    ; shift a whole 4 bytes to the left by 1 bit
    ; >> 15 (logical shift right because b4 is uint32_t)
    ldi r18, 15
    call shift_right_logical
    
    sts b4, r22
    sts b4+1, r23
    sts b4+2, r24
    sts b4+3, r25

    ; 3. initial pressure (b7, p)
    
    ; b7 = ((uint32_t)up - b3) * 50000
    ; up (raw_pressure) -> r22:r25 (zero-extend)
    lds r22, raw_pressure
    lds r23, raw_pressure+1
    clr r24
    clr r25
    
    ; - b3
    lds r18, b3
    lds r19, b3+1
    lds r20, b3+2
    lds r21, b3+3
    call __subsi3              ; r22:r25 = (up - b3)
    
    ; * 50000 (0x0000C350)
    ldi r18, 0x50
    ldi r19, 0xC3
    clr r20
    clr r21
    call __mulsi3              ; r22:r25 = b7
    
    sts b7, r22
    sts b7+1, r23
    sts b7+2, r24
    sts b7+3, r25

    ; if (b7 < 0x80000000)
    ; 0x80000000 only has bit 31 set. 
    ; so checking if b7 < 0x80000000 is just checking bit 7 of r25
    sbrc r25, 7
    rjmp b7_greater_or_equal

b7_less_than:
    ; p = (b7 * 2) / b4
    ; b7 * 2 (shift left 1)
    lsl r22
    rol r23
    rol r24
    rol r25
    
    ; / b4
    lds r18, b4
    lds r19, b4+1
    lds r20, b4+2
    lds r21, b4+3
    
    ; b4 and b7 are uint32_t
    ; the division must be unsigned
    call __udivsi3             ; r22:r25 = p
    rjmp save_p

b7_greater_or_equal:
    ; p = (b7 / b4) * 2
    lds r18, b4
    lds r19, b4+1
    lds r20, b4+2
    lds r21, b4+3
    
    call __udivsi3             ; r22:r25 = b7 / b4
    
    ; * 2
    lsl r22
    rol r23
    rol r24
    rol r25                    ; r22:r25 = p

save_p:
    sts p, r22
    sts p+1, r23
    sts p+2, r24
    sts p+3, r25

    ; 4. real pressure (p)
    
    ; x1 = (p >> 8) * (p >> 8)
    ; p is already in r22:r25
    ldi r18, 8
    call shift_right_logical   ; r22:r25 = p >> 8
    
    ; square it
    mov r18, r22
    mov r19, r23
    mov r20, r24
    mov r21, r25
    call __mulsi3              ; r22:r25 = (p >> 8) * (p >> 8)
    
    ; x1 = (x1 * 3038) >> 16
    ; * 3038 (0x0BDE)
    ldi r18, 0xDE
    ldi r19, 0x0B
    clr r20
    clr r21
    call __mulsi3
    
    ; >> 16 (discard r22, r23 and sign extend r24:r25)
    call extend_16_to_32
    
    sts x1, r22
    sts x1+1, r23
    sts x1+2, r24
    sts x1+3, r25

    ; x2 = (-7357 * p) >> 16
    lds r22, p
    lds r23, p+1
    lds r24, p+2
    lds r25, p+3
    
    ; -7357 is 0xFFFFE343 in 32-bit two's complement.
    ldi r18, 0x43
    ldi r19, 0xE3
    ldi r20, 0xFF
    ldi r21, 0xFF
    call __mulsi3
    
    ; >> 16
    call extend_16_to_32
    
    ; save x2
    sts x2, r22
    sts x2+1, r23
    sts x2+2, r24
    sts x2+3, r25

    ; p = p + ((x1 + x2 + 3791) >> 4)
    ; x1 + x2
    mov r18, r22
    mov r19, r23
    mov r20, r24
    mov r21, r25
    
    lds r22, x1
    lds r23, x1+1
    lds r24, x1+2
    lds r25, x1+3
    
    call __addsi3
    
    ; + 3791 (0x0ECF)
    ldi r18, 0xCF
    ldi r19, 0x0E
    clr r20
    clr r21
    call __addsi3
    
    ; >> 4
    ldi r18, 4
    call shift_right_arithmetic
    
    ; + p
    mov r18, r22
    mov r19, r23
    mov r20, r24
    mov r21, r25
    
    lds r22, p
    lds r23, p+1
    lds r24, p+2
    lds r25, p+3
    
    call __addsi3
    
    sts p, r22
    sts p+1, r23
    sts p+2, r24
    sts p+3, r25
    ret

.global __addsi3

__addsi3:
    add r22, r18
    adc r23, r19
    adc r24, r20
    adc r25, r21
    ret

.global __subsi3

__subsi3:
    sub r22, r18
    sbc r23, r19
    sbc r24, r20
    sbc r25, r21
    ret


.global __divsi3

__divsi3:
    call __divmodsi4
    mov r22, r18
    mov r23, r19
    mov r24, r20
    mov r25, r21
    ret

.global __udivsi3

__udivsi3:
    call __udivmodsi4
    mov r22, r18
    mov r23, r19
    mov r24, r20
    mov r25, r21
    ret
