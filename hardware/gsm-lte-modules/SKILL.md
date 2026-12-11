---
name: gsm-lte-modules
description: "GSM, LTE, and NB-IoT module interfacing: SIM800/SIM7000 AT commands, logic shifting, and power constraints."
---

# gsm-lte-modules

**Goal**: Interface cellular modems (SIM800L, SIM7000G, A7670) with microcontrollers to send text messages, perform HTTP(s) requests, or establish PPP TCP/IP bridges.

## 1. Power Requirements (Crucial)

The bare SIM800L specifies 3.4–4.4 V at VBAT, 4.0 V nominal, with transmit bursts up to 2 A. Use short, low-impedance supply connections, common ground and the specified local decoupling. Check VBAT at the module during transmit bursts if it resets. A carrier board can have its own regulator and input range. [SIM800L hardware design, §4.1](https://simcom.ee/documents/SIM800L/SIM800L%28MT6261%29_Hardware%20Design_V1.01.pdf)

## 2. UART and Logic Levels

Check the modem's UART domain and the carrier schematic separately from VBAT. Verify both the maximum input voltage and the receiving side's high threshold in each direction. Use a UART level translator when the two sides are incompatible.

## 3. The AT Command Sequence

The SIM800 command-line terminator defaults to carriage return (`\r`). Send only the command text.

```text
AT                  // Check communication. Expect: OK
AT+CPIN?            // Check if SIM is unlocked. Expect: +CPIN: READY
AT+CSQ              // RSSI 0–31; 99 means unknown or not detectable.
AT+CGATT?           // Check GPRS attachment. Expect: +CGATT: 1
```

### Making an HTTP GET Request (SIM800)
```text
AT+SAPBR=3,1,"Contype","GPRS"
AT+SAPBR=3,1,"APN","internet"   // Set APN of your carrier
AT+SAPBR=1,1
AT+HTTPINIT
AT+HTTPPARA="CID",1
AT+HTTPPARA="URL","http://example.com/api"
AT+HTTPACTION=0                 // 0 = GET
AT+HTTPREAD                     // After +HTTPACTION: 0,<status>,<length> reports a body
AT+HTTPTERM
AT+SAPBR=0,1                    // Close the bearer when the application is finished
```

The immediate `OK` for `AT+HTTPACTION` confirms command acceptance. Wait for its asynchronous result, then inspect the status and length before reading. This bearer sequence is specific to SIM800 firmware. [SIMCom SIM800 AT Command Manual](https://en.simcom.com/product/SIM800.html)

For location diagnostics, a serving-cell identifier supports a coarse area estimate. More precise network positioning uses additional measurements. [3GPP positioning methods, §8](https://www.etsi.org/deliver/etsi_ts/136300_136399/136305/16.05.00_60/ts_136305v160500p.pdf)
