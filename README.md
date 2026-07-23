# Model Rocket Flight Computer

This project is a custom Model Rocket Flight Computer built for the ATmega328P microcontroller. This project is written entirely in AVR Assembly intended for a college project. It is designed to handle flight state detection, Thrust Vector Control (TVC), and real-time telemetry transmission during a rocket's flight.

## How It Works

The core of the flight computer relies on a five-stage state machine that tracks the rocket's current phase of flight based on sensor data. It communicates with an MPU6050 via I2C to get acceleration and gyroscope readings, and a BMP180 barometer to calculate altitude.

Here is a breakdown of the flight states:
*   **Pad Idle (State 0):** The system waits on the launch pad. It constantly reads the Z-axis acceleration and waits for a spike greater than 1.5g for at least 100ms to confirm liftoff.
*   **Powered Ascent (State 1):** Once liftoff is detected, the Thrust Vector Control (TVC) becomes active. The computer runs PID calculations on the pitch and roll axes to keep the rocket flying straight, outputting PWM signals to adjust the servos. It simultaneously looks for motor burnout, which is triggered when acceleration drops below 0.5g for 150ms.
*   **Coasting (State 2):** The motor has burned out, and the rocket is coasting to its maximum altitude. The system monitors the barometer and detects apogee when the altitude decreases three times in a row.
*   **Descent (State 3):** Apogee has been reached. Parachute deployment is triggered (represented by descent LEDs). The system now waits for landing, which is confirmed when the altitude remains stable for 3 consecutive seconds.
*   **Landed (State 4):** The rocket has safely landed. A recovery buzzer is activated to help locate the rocket, and the system continues to broadcast final telemetry data over UART.

## How to run this in Wokwi

Since the project is written in raw assembly, the code must be compiled into a `.hex` file before execution in Wokwi. 

1.  Ensure the Arduino IDE is installed on the computer. The provided build script relies on the `avr-gcc` toolchain bundled with Arduino to compile the assembly files.
2.  Open a PowerShell terminal in the project folder and run the `compile.ps1` script. The script will automatically find the compiler, build all the `.S` files in the `src` folder, and output a `firmware.hex` file.
3.  Open the pre-configured Wokwi simulation using the link provided in the `Circuit.txt` file (https://wokwi.com/projects/468711421697738753).
4.  Upload the generated `firmware.hex` file into the Wokwi project. This is done by clicking on any of the editor pages and pressing Fn + F1 in the Wokwi editor and selecting the upload firmware option, or by replacing the existing hex file in the project files.
5.  Start the simulation. Click on the MPU6050 or BMP180 modules in Wokwi to change the slider values, allowing manual simulation of launch G-forces or altitude pressure drops to trigger the different flight states.
