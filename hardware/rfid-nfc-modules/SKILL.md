---
name: rfid-nfc-modules
description: "RFID/NFC reading and writing: Mifare Classic, PN532 vs RC522, APDUs, and microcontroller SPI/I2C connections."
---

# rfid-nfc-modules

Match the reader to the tag's frequency and protocol. Both readers below operate at 13.56 MHz. A 125 kHz fob requires a separate compatible LF reader.

## 1. Module Differences

- **MFRC522**: Common Arduino breakouts use SPI and 3.3 V logic. The IC also supports I²C and serial UART; verify which interface the board exposes and the host library implements. [MFRC522 data sheet](https://www.nxp.com/docs/en/data-sheet/MFRC522.pdf)
- **PN532**: Supports reader/writer and card-emulation modes. Host interfaces include SPI, I²C and high-speed UART (HSU). Check the carrier's switches, jumpers or fixed straps for interface selection. [PN532 data sheet](https://www.nxp.com/docs/en/nxp/data-sheets/PN532_C1.pdf)

## 2. Authentication & Sectors (MIFARE Classic 1K)

A standard Mifare Classic 1K tag has 16 sectors, each with 4 blocks.
- **Block 0 of Sector 0**: Manufacturer block, write-protected on genuine MIFARE Classic EV1 cards. Inspect the UID length returned by the reader. [NXP memory organization](https://www.nxp.com/docs/en/data-sheet/MF1S50YYX_V1.pdf)
- **Block 3 of each Sector**: The "Trailer" block. Stores Key A, Key B, and the access conditions for that sector.
- Sector access conditions determine which authenticated key can perform each operation. A UID read establishes tag selection only.

## 3. Programming (Arduino + MFRC522)

```cpp
#include <SPI.h>
#include <MFRC522.h>

#define SS_PIN 10
#define RST_PIN 9
MFRC522 rfid(SS_PIN, RST_PIN);

void setup() {
  Serial.begin(9600);
  SPI.begin(); 
  rfid.PCD_Init(); 
}

void loop() {
  // Look for a new card
  if ( ! rfid.PICC_IsNewCardPresent()) return;
  // Verify it has been read
  if ( ! rfid.PICC_ReadCardSerial()) return;

  Serial.print("UID:");
  for (byte i = 0; i < rfid.uid.size; i++) {
    if (rfid.uid.uidByte[i] < 0x10) Serial.print('0');
    Serial.print(rfid.uid.uidByte[i], HEX);
    Serial.print(" ");
  }
  Serial.println();

  rfid.PICC_HaltA();
}
```

Format each UID byte as two hexadecimal digits and preserve the reader's reported length when recording it. A UID does not authenticate a credential. [MFRC522 library guidance](https://github.com/miguelbalboa/rfid#security)
