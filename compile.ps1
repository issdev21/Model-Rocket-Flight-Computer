$ErrorActionPreference = "Stop"

Write-Host "Searching for Arduino avr-gcc installation..." -ForegroundColor Cyan

# Common locations for Arduino IDE's avr-gcc
$searchPaths = @(
    "C:\Program Files\Arduino",
    "C:\Program Files (x86)\Arduino",
    "$env:LOCALAPPDATA\Arduino15\packages\arduino\tools"
)

$avrGccPath = $null

foreach ($path in $searchPaths) {
    if (Test-Path $path) {
        # Search for avr-gcc.exe inside these directories
        $found = Get-ChildItem -Path $path -Recurse -Filter "avr-gcc.exe" -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($found) {
            $avrGccPath = $found.DirectoryName
            break
        }
    }
}

if (-not $avrGccPath) {
    Write-Host "Error: Could not find avr-gcc.exe in Arduino folders!" -ForegroundColor Red
    Write-Host "Make sure Arduino IDE is installed."
    exit 1
}

Write-Host "Found avr-gcc at: $avrGccPath" -ForegroundColor Green

# Add it to the PATH temporarily for this script
$env:PATH = "$avrGccPath;" + $env:PATH

# The toolchain also needs avr-objcopy, which is in the same folder
Write-Host "`nCompiling the flight computer..." -ForegroundColor Cyan

# Step 1: Compile all .S files into an ELF binary
avr-gcc -mmcu=atmega328p -Os -o firmware.elf `
    src/gpio.S `
    src/i2c.S `
    src/uart.S `
    src/timer.S `
    src/pwm_servo.S `
    src/bmp180.S `
    src/mpu6050.S `
    src/pid.S `
    src/altitude.S `
    src/main.S `
    -lm `
    -lgcc

if ($LASTEXITCODE -ne 0) {
    Write-Host "Compilation failed!" -ForegroundColor Red
    exit 1
}
Write-Host "Compilation successful (firmware.elf)" -ForegroundColor Green

# Step 2: Convert ELF to HEX for Wokwi
Write-Host "Converting to HEX format..." -ForegroundColor Cyan
avr-objcopy -O ihex -R .eeprom firmware.elf firmware.hex

if ($LASTEXITCODE -ne 0) {
    Write-Host "Conversion failed!" -ForegroundColor Red
    exit 1
}

Write-Host "`nSUCCESS! firmware.hex has been generated." -ForegroundColor Green
Write-Host "You can now upload firmware.hex to Wokwi." -ForegroundColor Yellow
