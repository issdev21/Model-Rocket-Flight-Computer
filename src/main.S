#define __SFR_OFFSET 0x00
#include "avr/io.h"

.section .progmem.data

str_state:  .asciz "ST:"
str_alt:    .asciz " ALT:"
str_acc:    .asciz " ACC:"
str_pitch:  .asciz " P:"
str_roll:   .asciz " Y:"
str_yaw:    .asciz " R:"
str_m:      .asciz "m"

.section .bss

current_state:     .space 1
sustain_timer:     .space 4
sustain_active:    .space 1
prev_altitude:     .space 4
apogee_count:      .space 1
velocity_estimate: .space 4

.section .text

.global main

main:
    ; set up stack pointer
    ldi r16, hi8(RAMEND)
    out SPH, r16
    ldi r16, lo8(RAMEND)
    out SPL, r16

    ; initialize all peripherals
    call gpio_init
    call uart_init

    ; print debug message "BOOT\r\n"
    ldi r24, 'B'
    call transmit_data
    ldi r24, 'O'
    call transmit_data
    ldi r24, 'O'
    call transmit_data
    ldi r24, 'T'
    call transmit_data
    call print_newline

    call timer_init
    call i2c_init
    call servo_init
    call mpu6050_init
    call bmp180_init

    ; take initial pressure reading to use as ground-level baseline
    call bmp180_start_temp
    call delay_5ms
    call bmp180_read_raw_temp
    call bmp180_start_pressure
    call delay_5ms
    call bmp180_read_raw_pressure
    call bmp_compute_pressure   ; true pressure -> r22:r25
    call altitude_init          ; store as P0

    ; set state to pad_idle (0)
    clr r16
    sts current_state, r16

    call led_idle_on

    rjmp main_loop

; wait approximately 5ms using the millisecond counter
delay_5ms:
    push r2
    push r3
    push r4
    push r5
    call get_millis
    ; save start time to callee-saved registers
    mov r2, r22
    mov r3, r23
    mov r4, r24
    mov r5, r25
delay_5ms_loop:
    call get_millis
    sub r22, r2
    sbc r23, r3
    sbc r24, r4
    sbc r25, r5
    ; check if at least 5ms elapsed (low byte >= 5 is sufficient for 5ms)
    cpi r22, 5
    brlo delay_5ms_loop
    pop r5
    pop r4
    pop r3
    pop r2
    ret

main_loop:
    ; read imu sensors
    call mpu6050_read_accel
    call mpu6050_read_gyro

    ; read barometer and compute altitude
    call bmp180_start_temp
    call delay_5ms
    call bmp180_read_raw_temp
    call bmp180_start_pressure
    call delay_5ms
    call bmp180_read_raw_pressure
    ; call calculate_altitude 
    lds r22, gyro_y
    lds r23, gyro_y + 1
    
    ; Convert 16-bit integer to 32-bit float for current_altitude
    call extend_16_to_32
    call __floatsisf
    sts current_altitude, r22
    sts current_altitude + 1, r23
    sts current_altitude + 2, r24
    sts current_altitude + 3, r25


    ; dispatch to the correct state handler
    lds r16, current_state
    cpi r16, 0
    brne not_idle
    rjmp state_pad_idle
not_idle:
    cpi r16, 1
    brne not_powered
    rjmp state_powered
not_powered:
    cpi r16, 2
    brne not_coasting
    rjmp state_coasting
not_coasting:
    cpi r16, 3
    brne not_descent
    rjmp state_descent
not_descent:
    rjmp state_landed

after_state:
    call print_telemetry
    rjmp main_loop

; state 0: wait for liftoff (accel_z > 24576 = ~1.5g for 100ms)
state_pad_idle:
    lds r24, accel_z
    lds r25, accel_z + 1

    ldi r16, lo8(24576)     ; liftoff threshold low byte (0x00)
    ldi r17, hi8(24576)     ; liftoff threshold high byte (0x60)
    cp r24, r16
    cpc r25, r17
    brlt not_liftoff        ; accel_z < threshold, not launching

    ; accel above threshold, check sustain timer
    lds r16, sustain_active
    cpi r16, 1
    breq check_liftoff_time

    ; start the sustain timer
    ldi r16, 1
    sts sustain_active, r16
    call get_millis
    sts sustain_timer, r22
    sts sustain_timer + 1, r23
    sts sustain_timer + 2, r24
    sts sustain_timer + 3, r25
    rjmp after_state

check_liftoff_time:
    call get_millis
    lds r18, sustain_timer
    lds r19, sustain_timer + 1
    lds r20, sustain_timer + 2
    lds r21, sustain_timer + 3
    ; elapsed = current - start
    sub r22, r18
    sbc r23, r19
    sbc r24, r20
    sbc r25, r21
    cpi r22, 100
    brlo after_state        ; elapsed < 100ms, keep waiting

    ; liftoff confirmed, transition to powered_ascent (state 1)
    ldi r16, 1
    sts current_state, r16
    clr r16
    sts sustain_active, r16
    call all_off
    call led_flight_on
    rjmp after_state

not_liftoff:
    clr r16
    sts sustain_active, r16
    rjmp after_state

; state 1: tvc active, detect burnout (accel_z < 8192 = ~0.5g for 150ms)
state_powered:
    ; run pid on pitch axis (gyro_x)
    lds r24, gyro_x
    lds r25, gyro_x + 1
    call pid_compute        ; pid output -> r24:r25

    ; servo pulse = 3000 + pid_output (center = 3000us)
    ldi r16, lo8(3000)
    ldi r17, hi8(3000)
    add r24, r16
    adc r25, r17

    ; clamp between 2000 and 4000
    ldi r16, lo8(4000)
    ldi r17, hi8(4000)
    cp r24, r16
    cpc r25, r17
    brlt pitch_not_over
    mov r24, r16
    mov r25, r17
pitch_not_over:
    ldi r16, lo8(2000)
    ldi r17, hi8(2000)
    cp r16, r24
    cpc r17, r25
    brlt pitch_not_under
    mov r24, r16
    mov r25, r17
pitch_not_under:
    call servo_set_x

    ; run pid on roll axis (gyro_y)
    lds r24, gyro_y
    lds r25, gyro_y + 1
    call pid_compute
    ldi r16, lo8(3000)
    ldi r17, hi8(3000)
    add r24, r16
    adc r25, r17
    ldi r16, lo8(4000)
    ldi r17, hi8(4000)
    cp r24, r16
    cpc r25, r17
    brlt roll_not_over
    mov r24, r16
    mov r25, r17
roll_not_over:
    ldi r16, lo8(2000)
    ldi r17, hi8(2000)
    cp r16, r24
    cpc r17, r25
    brlt roll_not_under
    mov r24, r16
    mov r25, r17
roll_not_under:
    call servo_set_y

    ; check for burnout: accel_z < 8192
    lds r24, accel_z
    lds r25, accel_z + 1
    
    ldi r18, lo8(8192)
    ldi r19, hi8(8192)
    cp r24, r18
    cpc r25, r19
    brge not_burnout

    ; accel below burnout threshold, check sustain timer
    lds r16, sustain_active
    cpi r16, 1
    breq check_burnout_time

    ldi r16, 1
    sts sustain_active, r16
    call get_millis
    sts sustain_timer, r22
    sts sustain_timer + 1, r23
    sts sustain_timer + 2, r24
    sts sustain_timer + 3, r25
    rjmp after_state

check_burnout_time:
    call get_millis
    lds r18, sustain_timer
    lds r19, sustain_timer + 1
    lds r20, sustain_timer + 2
    lds r21, sustain_timer + 3
    sub r22, r18
    sbc r23, r19
    sbc r24, r20
    sbc r25, r21
    cpi r22, 150
    brsh burnout_time_ok
    rjmp after_state        ; elapsed < 150ms, keep waiting
burnout_time_ok:

    ; burnout confirmed, transition to coasting (state 2)
    ldi r16, 2
    sts current_state, r16
    clr r16
    sts sustain_active, r16
    sts apogee_count, r16
    call servo_center
    call pid_reset
    rjmp after_state

not_burnout:
    clr r16
    sts sustain_active, r16
    rjmp after_state

; state 2: coasting, detect apogee (altitude decreasing 3 times in a row)
state_coasting:
    ; load current altitude (float) into r22:r25
    lds r22, current_altitude
    lds r23, current_altitude + 1
    lds r24, current_altitude + 2
    lds r25, current_altitude + 3

    ; load prev altitude into r18:r21
    lds r18, prev_altitude
    lds r19, prev_altitude + 1
    lds r20, prev_altitude + 2
    lds r21, prev_altitude + 3

    ; compare current < prev using float comparison
    call __cmpsf2           ; result in r24: negative if current < prev

    ; update prev_altitude = current_altitude before branching
    lds r16, current_altitude
    sts prev_altitude, r16
    lds r16, current_altitude + 1
    sts prev_altitude + 1, r16
    lds r16, current_altitude + 2
    sts prev_altitude + 2, r16
    lds r16, current_altitude + 3
    sts prev_altitude + 3, r16

    ; check comparison result
    tst r24
    brpl altitude_not_falling   ; result >= 0 means current >= prev

    ; altitude is falling, increment apogee counter
    lds r16, apogee_count
    inc r16
    sts apogee_count, r16
    cpi r16, 3
    brsh apogee_time_ok
    rjmp after_state        ; not 3 consecutive decreases yet
apogee_time_ok:

    ; apogee confirmed, transition to descent (state 3)
    ldi r16, 3
    sts current_state, r16
    clr r16
    sts apogee_count, r16
    call led_chute_on
    call led_descent_on
    rjmp after_state

altitude_not_falling:
    clr r16
    sts apogee_count, r16
    rjmp after_state

; state 3: descent, detect landing (altitude stable for 3 seconds)
state_descent:
    ; load current and prev altitude for comparison
    lds r22, current_altitude
    lds r23, current_altitude + 1
    lds r24, current_altitude + 2
    lds r25, current_altitude + 3

    lds r18, prev_altitude
    lds r19, prev_altitude + 1
    lds r20, prev_altitude + 2
    lds r21, prev_altitude + 3

    ; compute difference = current - prev
    call __subsf3           ; r22:r25 = current - prev

    ; take absolute value of the float (clear sign bit)
    andi r25, 0x7F

    ; update prev_altitude
    lds r16, current_altitude
    sts prev_altitude, r16
    lds r16, current_altitude + 1
    sts prev_altitude + 1, r16
    lds r16, current_altitude + 2
    sts prev_altitude + 2, r16
    lds r16, current_altitude + 3
    sts prev_altitude + 3, r16

    ; load 1.0 constant as threshold (change < 1.0m means stable)
    ; 1.0 in IEEE 754 float is 0x3F800000
    ; r25 = 0x3F, r24 = 0x80, r23 = 0x00, r22 = 0x00
    ldi r18, 0x00
    ldi r19, 0x00
    ldi r20, 0x80
    ldi r21, 0x3F
    call __cmpsf2           ; compare |diff| with 1.0

    ; if r24 < 0, |diff| < 1.0 (altitude is stable)
    tst r24
    brpl altitude_still_moving

    ; altitude is stable, check sustain timer
    lds r16, sustain_active
    cpi r16, 1
    breq check_landing_time

    ldi r16, 1
    sts sustain_active, r16
    call get_millis
    sts sustain_timer, r22
    sts sustain_timer + 1, r23
    sts sustain_timer + 2, r24
    sts sustain_timer + 3, r25
    rjmp after_state

check_landing_time:
    push r2
    push r3
    call get_millis
    lds r18, sustain_timer
    lds r19, sustain_timer + 1
    lds r20, sustain_timer + 2
    lds r21, sustain_timer + 3
    sub r22, r18
    sbc r23, r19
    sbc r24, r20
    sbc r25, r21
    ; check if elapsed >= 3000ms (lo16 of 3000 is 0xBB8)
    ; check high byte first, then low byte
    ldi r16, hi8(3000)
    cp r23, r16
    brlo not_landed_yet
    brne landed_confirmed
    ldi r16, lo8(3000)
    cp r22, r16
    brlo not_landed_yet

landed_confirmed:
    pop r3
    pop r2
    ldi r16, 4
    sts current_state, r16
    clr r16
    sts sustain_active, r16
    call all_off
    call buzzer_on
    rjmp after_state

not_landed_yet:
    pop r3
    pop r2
    rjmp after_state

altitude_still_moving:
    clr r16
    sts sustain_active, r16
    rjmp after_state

; state 4: rocket has landed, buzzer on, keep printing telemetry
state_landed:
    rjmp after_state

; format and send sensor data over uart
print_telemetry:
    ; state number
    ldi r24, lo8(str_state)
    ldi r25, hi8(str_state)
    call transmit_string_flash
    lds r24, current_state
    clr r25
    call transmit_number

    ; altitude (convert float to int32 first)
    ldi r24, lo8(str_alt)
    ldi r25, hi8(str_alt)
    call transmit_string_flash
    lds r22, current_altitude
    lds r23, current_altitude + 1
    lds r24, current_altitude + 2
    lds r25, current_altitude + 3
    call __fixsfsi          ; float -> int32 in r22:r25
    mov r24, r22
    mov r25, r23
    call transmit_number
    ldi r24, lo8(str_m)
    ldi r25, hi8(str_m)
    call transmit_string_flash

    ; z-axis acceleration
    ldi r24, lo8(str_acc)
    ldi r25, hi8(str_acc)
    call transmit_string_flash
    lds r24, accel_z
    lds r25, accel_z + 1
    call transmit_number

    ; pitch (gyro_x)
    ldi r24, lo8(str_pitch)
    ldi r25, hi8(str_pitch)
    call transmit_string_flash
    lds r24, gyro_x
    lds r25, gyro_x + 1
    call transmit_number

    ; roll (gyro_y)
    ldi r24, lo8(str_roll)
    ldi r25, hi8(str_roll)
    call transmit_string_flash
    lds r24, gyro_y
    lds r25, gyro_y + 1
    call transmit_number

    ; yaw (gyro_z)
    ldi r24, lo8(str_yaw)
    ldi r25, hi8(str_yaw)
    call transmit_string_flash
    lds r24, gyro_z
    lds r25, gyro_z + 1
    call transmit_number

    call print_newline
    ret
