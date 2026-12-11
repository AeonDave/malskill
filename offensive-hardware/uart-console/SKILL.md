---
name: uart-console
description: Identification, connection, and exploitation of UART serial consoles (U-Boot/Barebox interrupt, bootargs patching) during hardware assessments.
---

# uart-console

Use when physical access is available, and you need an interactive root shell without desoldering chips or risking firmware corruption.

## 1. Pin identification

- **Visual**: Look for 3-4 unpopulated through-holes or test pads near the SoC.
- **Multimeter**:
  1. Check continuity to a known circuit ground with power removed. A shield can be isolated from signal ground. [Continuity measurement](https://www.fluke.com/en-us/learn/blog/digital-multimeters/how-to-test-for-continuity)
  2. For voltage measurements, use that reference and compare the I/O rail with the adapter's input ratings. Header supply voltage and signal levels can differ.
  3. A non-inverted logic-level UART idles high relative to its I/O rail. A steady voltage alone cannot identify TX, RX or a power pin. Use the board documentation to confirm the pinout.
- **JTAGulator**: Use UART scan capability if pads are unlabeled/dense.

## 2. Connection

For passive capture on a self-powered board, connect signal ground and the compatible receiver input only. Leave the adapter's TX and power output disconnected. Check the input's operating range and logic threshold before attaching it. [Analyzer voltage limits](https://www.saleae.com/support/specifications-hardware/electrical-characteristics/supported-voltages)

```bash
# Try standard baud rates: 115200, 57600, 38400, 19200, 9600
screen /dev/ttyUSB0 115200
# or
minicom -D /dev/ttyUSB0 -b 115200
```
*If output is garbled, cycle through baud rates. Check logic analyzer for precise rate if needed.*

## 3. Bootloader exploitation (U-Boot)

Monitor output closely on power-on.
- Prompt: `Hit any key to stop autoboot`. Press immediately.

**Key U-Boot commands:**
```bash
printenv         # Dump environment variables (credentials, boot paths, keys)
md 0x80000000    # Hex dump memory (hunt for loaded keys/passwords)
boot             # Resume boot process
```

**Drop to shell (root init bypass):**
```bash
# Replace normal init with a shell to bypass authentication
setenv bootargs 'console=ttyS0,115200 root=/dev/mtdblock2 init=/bin/sh'
boot
```

## 4. Secure boot bypass patterns

If U-Boot enforces verified boot (`CONFIG_SECUREBOOT`):
1. Read signing keys from NAND/SPI mapping (sometimes unprotected).
2. Patch U-Boot env locally to drop `CONFIG_SECUREBOOT` (requires SPI write).
3. Voltage glitching on SoC VCC rail exactly during signature verification branching.
