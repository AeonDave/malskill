---
name: spi-flash
description: In-circuit and out-of-circuit SPI/NAND flash dumping and writing using flashrom and CH341A/FT232H.
---

# spi-flash

Use when UART is unavailable, or a full firmware extraction/patching loop is required.

## 1. Identification and connection

- Look for 8-pin or 16-pin SOIC chips near the SoC (e.g., Winbond `W25Q*`, Macronix `MX25L*` or GigaDevice `GD25Q*`).
- **In-circuit**: Disconnect board power before attaching the clip. Supplying the flash through its VCC pin can back-power other components even with board power disconnected. Check the board's power topology before applying a supply. [flashrom in-system notes](https://github.com/flashrom/flashrom/blob/main/doc/user_docs/in_system.rst)
- **Out-of-circuit**: Desolder using hot air, clean pads, mount in programming socket. (Safest for signal integrity, but destructive).

## 2. Reading firmware (flashrom)

**Rule**: Read at least twice, and ensure hashes match before proceeding. Variance indicates bad clip contact or SoC contention.

Do not clip a powered x86 board: read the flash from the running OS first (`chipsec_util.py spi dump rom.bin`) or power off; the chipsec posture check in `offensive-techniques/hardware-technique/SKILL.md` (x86 platform firmware posture) says whether the clip is needed at all.

```bash
# Read attempt 1
flashrom -p ch341a_spi -r fw_dump1.bin

# Read attempt 2
flashrom -p ch341a_spi -r fw_dump2.bin

# Verification
md5sum fw_dump1.bin fw_dump2.bin
```
If the flash rail sags or components elsewhere on the board become powered, disconnect the programmer. Verify the chip's supply range and the board's rail isolation before reconnecting. Raising VCC to compensate can exceed the flash rating.

## 3. Writing firmware

**Rule**: Always backup original raw dump offline before writing.

```bash
# Write modified firmware back
flashrom -p ch341a_spi -w fw_patched.bin
```

After a write or erase, flashrom verifies the chip against the image by default; `-n`/`--noverify` skips it and `-v <file>` verifies alone. After a failed write or erase do not reboot or power off (flashrom's own warning: the chip is in an unknown state) — recover in the same power cycle ([flashrom.c](https://github.com/flashrom/flashrom/blob/master/flashrom.c)).

## 4. Flash layout verification
Use `binwalk` to verify the read was successful and contains expected headers (not just `0xFF` or `0x00`).
```bash
binwalk fw_dump1.bin
# Expect: U-Boot header, Squashfs, JFFS2, TRX, or CramFS
# An x86 image starts with the Intel firmware descriptor, not a U-Boot header: classify the platform before looking for a bootloader
chipsec_util.py spidesc fw_dump1.bin      # parses the Intel descriptor and its regions; "not found" means not an x86 image
```

## References
- [references/ch341a-voltage-fix.md](references/ch341a-voltage-fix.md) — Load when using a CH341A programmer on 1.8V or 3.3V target flash chips.
