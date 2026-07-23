#define __SFR_OFFSET 0x00
#include "avr/io.h"

.section .bss

accel_x: .space 2
accel_y: .space 2
accel_z: .space 2
gyro_x:  .space 2
gyro_y:  .space 2
gyro_z:  .space 2

.section .text

.global accel_x
.global accel_y
.global accel_z
.global gyro_x
.global gyro_y
.global gyro_z
.global mpu6050_write_reg
.global mpu6050_init
.global mpu6050_read_accel
.global mpu6050_read_gyro

; helper to write a byte to a specific register
; r24 = register address
; r22 = value to write
mpu6050_write_reg:
    ; save callee registers we are about to use
    push r2
    push r3

    mov r2, r24
    mov r3, r22

    call i2c_start
    
    ; mpu6050 write address
    ldi r24, 0xD0
    call i2c_write

    ; send register address
    mov r24, r2
    call i2c_write

    ; send value
    mov r24, r3
    call i2c_write

    call i2c_stop

    ; restore callee registers
    pop r3
    pop r2
    ret

; wake up sensor and configure ranges
mpu6050_init:
    ; wake up (clear sleep bit in pwr_mgmt_1)
    ldi r24, 0x6B
    ldi r22, 0x00
    call mpu6050_write_reg

    ; accel config to +/- 2g
    ldi r24, 0x1C
    ldi r22, 0x00
    call mpu6050_write_reg

    ; gyro config to +/- 250 degrees/s
    ldi r24, 0x1B
    ldi r22, 0x00
    call mpu6050_write_reg

    ret

; read 3-axis accelerometer data
mpu6050_read_accel:
    ; save r2 since we use it to hold msb
    push r2

    ; point to accel_xout_h
    call i2c_start
    ldi r24, 0xD0
    call i2c_write
    ldi r24, 0x3B
    call i2c_write

    ; switch to read mode
    call i2c_start
    ldi r24, 0xD1
    call i2c_write

    ; read accel x
    call i2c_read_ack
    mov r2, r24
    call i2c_read_ack
    sts accel_x, r24
    sts accel_x+1, r2
    
    ; read accel y
    call i2c_read_ack
    mov r2, r24
    call i2c_read_ack
    sts accel_y, r24
    sts accel_y+1, r2

    ; read accel z (nack on last byte)
    call i2c_read_ack
    mov r2, r24
    call i2c_read_nack
    sts accel_z, r24
    sts accel_z+1, r2

    call i2c_stop
    
    pop r2
    ret

; read 3-axis gyroscope data
mpu6050_read_gyro:
    ; save r2 since we use it to hold msb
    push r2

    ; point to gyro_xout_h
    call i2c_start
    ldi r24, 0xD0
    call i2c_write
    ldi r24, 0x43
    call i2c_write

    ; switch to read mode
    call i2c_start
    ldi r24, 0xD1
    call i2c_write

    ; read gyro x
    call i2c_read_ack
    mov r2, r24
    call i2c_read_ack
    sts gyro_x, r24
    sts gyro_x+1, r2
    
    ; read gyro y
    call i2c_read_ack
    mov r2, r24
    call i2c_read_ack
    sts gyro_y, r24
    sts gyro_y+1, r2

    ; read gyro z (nack on last byte)
    call i2c_read_ack
    mov r2, r24
    call i2c_read_nack
    sts gyro_z, r24
    sts gyro_z+1, r2

    call i2c_stop
    
    pop r2
    ret
