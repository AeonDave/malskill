---
name: can-bus-modules
description: "CAN Bus interfacing for automotive/industrial networks using MCP2515 over SPI, baud rates, reading OBD-II frames."
---

# can-bus-modules

Configure an MCP2515 and transceiver to observe Classical CAN frames.

## 1. Hardware Stack

- **MCU**: check the breakout's SPI and interrupt levels, not just its supply rating. For an ESP32, use a 3.3 V-compatible interface or level translators. A 5 V `MISO` or `INT` exceeds the [3.6 V GPIO limit](https://docs.espressif.com/projects/esp-faq/en/latest/hardware-related/hardware-design.html#what-is-the-voltage-tolerance-of-gpios-of-esp-chips). Check that the controller also recognizes the MCU's high level on `SCK`, `MOSI` and `CS`.
- **Controller**: MCP2515 (Translates SPI from MCU into CAN format). Maintains transmit buffers and acceptance filters.
- **Transceiver**: TJA1050 or MCP2551 (Translates logic-level CAN from the MCP2515 into the differential `CAN_H` and `CAN_L` analog voltages required by the physical bus).
- **High-speed CAN bus**: terminate the twisted pair at its two physical ends with 120 Ω each. Leave a monitor's termination disabled when connecting it in the middle of an already terminated bus.

## 2. Setting Baud Rates & Oscillators

Match the existing bus bitrate before decoding. A node in listen-only mode sends neither acknowledgments nor error flags. A two-node bench with only a transmitter and a silent receiver needs a separate acknowledging node for normal transmission. [MCP2515 data sheet, operating modes](https://ww1.microchip.com/downloads/en/DeviceDoc/MCP2515-Family-Data-Sheet-DS20001801K.pdf)
- Make sure you initialize the library with the exact crystal oscillator speed attached to your MCP2515 board (commonly 8 MHz or 16 MHz).

## 3. Standard vs Extended Frames

- **Standard Frame**: 11-bit ID. (e.g., `0x7DF`). Used heavily in standard automotive.
- **Extended Frame**: 29-bit ID. (e.g., `0x18DAF100`). Often seen in heavy duty (J1939) or specialized sensors.
- A Classical CAN data frame carries 0–8 bytes. A remote request carries no data. The MCP2515 does not decode CAN FD frames.

## 4. Listen-only reader ([MCP_CAN_lib](https://github.com/coryjfowler/MCP_CAN_lib))

```cpp
#include <SPI.h>
#include <mcp_can.h>

const int spiCSPin = 10;
MCP_CAN CAN(spiCSPin);

void setup() {
    Serial.begin(115200);
    // Initialize exactly for 500k baud and 8MHz crystal
    while (CAN_OK != CAN.begin(MCP_ANY, CAN_500KBPS, MCP_8MHZ)) {
        Serial.println("CAN init fail, retry...");
        delay(100);
    }
    if (CAN.setMode(MCP_LISTENONLY) != CAN_OK) {
        Serial.println("Cannot enter listen-only mode");
        for (;;) { delay(1000); }
    }
}

void loop() {
    long unsigned int rxId;
    unsigned char len = 0;
    unsigned char rxBuf[8];

    if (CAN_MSGAVAIL == CAN.checkReceive()) {
        if (CAN.readMsgBuf(&rxId, &len, rxBuf) != CAN_OK) return;
        Serial.print("ID: "); Serial.print(rxId & 0x1FFFFFFFUL, HEX);
        if (rxId & 0x40000000UL) { Serial.println(" remote request"); return; }
        Serial.print(" Data: ");
        for(int i = 0; i<len; i++) {
            Serial.print(rxBuf[i], HEX); Serial.print(" ");
        }
        Serial.println();
    }
}
```
