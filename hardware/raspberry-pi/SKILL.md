---
name: raspberry-pi
description: "Raspberry Pi hardware interfacing: GPIO, I2C, SPI, UART, and Python programming for SBC hardware."
---

# raspberry-pi

**Goal**: Interface hardware peripherals (sensors, actuators, radios) with a Raspberry Pi running a standard Linux OS (Raspberry Pi OS).

## 1. Pinout & Buses

The 40-pin GPIO header provides multiple buses. 
- **Levels**: GPIO inputs are 3.3 V only. Level-shift 5 V signals before connecting them.
- **I2C**: Physical pins 3 (SDA) and 5 (SCL) have onboard 1.8 kΩ pull-ups to 3.3 V. Enable I2C using `raspi-config` or the matching boot configuration.
- **SPI**: Pins 19 (MOSI), 21 (MISO), 23 (SCLK), 24 (CE0), 26 (CE1).
- **UART**: `/dev/serial0` identifies the primary UART. On most boards it uses physical pins 8/10 (TX/RX); on Pi 5 it defaults to the dedicated debug header. For a peripheral, disable the login console on the chosen UART and enable the UART hardware. [Raspberry Pi UART configuration](https://www.raspberrypi.com/documentation/computers/configuration.html#configure-uarts)

## 2. Software Interfacing (Python)

Prefer `gpiozero` for simple UI/sensors and `smbus2` or `spidev` for deep bus control.

### I2C Scanner

List adapters with `i2cdetect -l`. Probe an address only if the device tolerates the SMBus probe transaction; some devices interpret probes as writes. [i2cdetect manual](https://manpages.debian.org/stable/i2c-tools/i2cdetect.8.en.html)

```bash
sudo apt install i2c-tools
i2cdetect -l
# Example for a probe-compatible device at 0x48 on bus 1
i2cdetect -y 1 0x48 0x48
```

### Python I2C Example
```python
from smbus2 import SMBus
with SMBus(1) as bus:
    # Read a byte from device 0x48, register 0x00
    b = bus.read_byte_data(0x48, 0)
```

## 3. Production Rules
- **Power**: Check the model's power schematic before feeding 5 V through the header. Drive motors through a rated external driver and supply.
- **Timing**: User-space GPIO toggles on Raspberry Pi OS can miss tight pulse deadlines. Use a hardware peripheral or separate microcontroller for timing-sensitive waveforms.
