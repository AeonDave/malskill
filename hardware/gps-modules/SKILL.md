---
name: gps-modules
description: "GPS/GNSS module interfacing: UART baud rates, NMEA sentence parsing, and PPS timing synchronization."
---

# gps-modules

**Goal**: Interface GPS/GNSS receivers (NEO-6M, NEO-M8N, ATGM336H) with microcontrollers to parse location, speed, and precision timing.

## 1. Hardware Connection

- **Interface**: UART / Serial.
- **UART**: The factory default for the NEO-6M and NEO-M8N is 9600 baud, 8N1. A previously configured receiver or carrier may use another rate. [NEO-M8 defaults](https://content.u-blox.com/sites/default/files/NEO-M8_DataSheet_%28UBX-13003366%29.pdf)
- **Wiring**: `TX (GPS) -> RX (MCU)`, `RX (GPS) -> TX (MCU)`.
- **PPS**: Check the configured time grid, edge and lock status before using a pulse for timing. An unlocked receiver can emit pulses. Pair a locked edge with a valid time message to identify its second. [u-blox M8 timing behavior](https://content.u-blox.com/sites/default/files/u-blox-M8-FWSPG301-MigrationGuide_AppNote_%28UBX-15028330%29.pdf)

## 2. NMEA Parsing (Arduino/C++)

The default NMEA output includes sentences such as the following. Multi-GNSS receivers can use other talker IDs such as `GN`.
- `$GPRMC`: Minimum Recommended Specific GPS/Transit data (Time, Lat, Lon, Speed).
- `$GPGSV`: Satellites in view.

**Library**: Use `TinyGPSPlus` for easy C++ parsing.

```cpp
#include <TinyGPS++.h>
#include <SoftwareSerial.h>

TinyGPSPlus gps;
SoftwareSerial gpsSerial(4, 3); // RX=4, TX=3

void setup() {
  Serial.begin(115200);
  gpsSerial.begin(9600);
}

void loop() {
  while (gpsSerial.available() > 0) {
    if (gps.encode(gpsSerial.read())) {
      if (gps.location.isUpdated() && gps.location.isValid()) {
        Serial.print("Lat: "); Serial.println(gps.location.lat(), 6);
        Serial.print("Lng: "); Serial.println(gps.location.lng(), 6);
      }
    }
  }
}
```

## 3. Antenna & Cold Starts
- For a repeatable acquisition check, start outdoors with a clear sky view. Cold-start time depends on retained receiver state, antenna placement and signal conditions. An indoor timeout alone cannot distinguish a wiring fault from weak reception.
