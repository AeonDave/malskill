---
name: lora-modules
description: "LoRa and LoRaWAN SPI module interfacing (SX1276, SX1262), frequency band tuning, and radio libraries."
---

# lora-modules

**Goal**: Establish long-range, low-power radio communication using Semtech LoRa transceivers (SX1276/SX1278, RFM95, SX1262) via SPI.

## 1. Hardware Interface

LoRa chips communicate via **SPI** and use a few extra interrupt pins to notify the MCU when a packet is received.
- `SCK`, `MISO`, `MOSI` -> Hardware SPI.
- `NSS` (Chip Select).
- `RST` (Reset pin).
- SX127x: the Arduino LoRa library uses `DIO0` for interrupt-driven operations. SX1262 drivers typically use `DIO1` for interrupts and `BUSY` for command readiness. Match the driver and wiring to the chip. [RadioLib SX1262 example](https://github.com/jgromes/RadioLib/blob/master/examples/SX126x/SX126x_Settings/SX126x_Settings.ino)

Power a 3.3 V module and its SPI signals within the module's specifications. Check for onboard regulation and level shifting before connecting a 5 V host.

## 2. Point-to-Point vs LoRaWAN

- **LoRa (Physical Layer)**: Two nodes talking directly to each other using the `RadioHead` (RH_RF95) or `LoRa` library. No network joining, no encryption by default.
- **LoRaWAN**: Choose a stack compatible with the transceiver, network version and regional parameters. Over-the-air activation derives session keys at join; activation by personalization provisions the session state. The key set differs between LoRaWAN 1.0.x and 1.1. [LoRaWAN specifications](https://resources.lora-alliance.org/technical-specifications)

## 3. Point-to-point example (SX127x with [Arduino LoRa](https://github.com/sandeepmistry/arduino-LoRa))

Use two modules rated for the same band. This example assumes 868 MHz hardware. The [SX1278](https://www.semtech.com/products/wireless-rf/lora-connect/sx1278) covers 137–525 MHz; a successful `LoRa.begin()` checks the chip version, not the module's RF band.

```cpp
#include <SPI.h>
#include <LoRa.h>

void setup() {
  Serial.begin(115200);
  // CS=10, reset=9, DIO0=2
  LoRa.setPins(10, 9, 2);

  if (!LoRa.begin(868E6)) {
    Serial.println("Starting LoRa failed!");
    while (1);
  }
}

void loop() {
  LoRa.beginPacket();
  LoRa.print("Hello from Malskill");
  LoRa.endPacket();
  delay(10000);
}
```

## 4. Spreading Factor (SF)
You can tune the signal using `LoRa.setSpreadingFactor(sf)`. 
- At fixed bandwidth, coding rate and payload size, a higher spreading factor trades longer airtime for improved receiver sensitivity. Verify packet delivery at the intended location and account for the longer transmit time in the energy budget.
