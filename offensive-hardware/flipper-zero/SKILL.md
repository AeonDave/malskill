---
name: flipper-zero
description: "Flipper Zero app development (FAP), Sub-GHz scripting, badUSB automation, and GPIO hardware bridging."
---

# flipper-zero

**Goal**: Develop Flipper Application Packages (FAPs) in C, create BadUSB/Ducky scripts, or interface the top GPIO pins with external hardware.

## 1. FAP Development (C API)

For a standalone app, run `ufbt` in the directory containing [`application.fam`](https://developer.flipper.net/flipperzero/doxygen/app_manifests.html). Set `apptype=FlipperAppType.EXTERNAL` and match `entry_point` to the C symbol. For C++ use C linkage.

```c
#include <furi.h>

int32_t my_app_app(void* context) {
    UNUSED(context);
    FURI_LOG_I("MY_APP", "Started");
    return 0;
}
```

With `entry_point="my_app_app"`, `ufbt launch` deploys the build to a USB-connected device. This smoke test logs once and exits. For a persistent UI, handle Back and release resources before returning; a delay loop alone has no exit path. If the device rejects the build, check the [firmware API major version and exported symbols](https://developer.flipper.net/flipperzero/doxygen/apps_on_sd_card.html) against the SDK used to build it.

## 2. GPIO Pinout

Use the [Flipper Zero header](https://docs.flipper.net/zero/gpio-and-modules), not the Flipper One pinout. Match the signal voltage to **3.3 V**; the 5 V supply is not a GPIO logic rating. Check I²C pull-up voltage on the peripheral before connecting it.

| Interface | Header pins (Flipper perspective) |
|---|---|
| USART | 13 TX (PB6), 14 RX (PB7); cross TX and RX and share ground |
| I²C3 | 15 SDA (PC1), 16 SCL (PC0); connect like signals |

Map [header numbers to MCU pads](https://github.com/flipperdevices/flipperzero-firmware/blob/dev/targets/f7/furi_hal/furi_hal_resources.c) before selecting a peripheral function ([STM32WB55, Table 18](https://www.st.com/resource/en/datasheet/stm32wb55rg.pdf#page=74)). Use `furi_hal_gpio_write()` for an initialized GPIO output, not while a peripheral owns the pin.

## 3. Sub-GHz

Using the CC1101 chip. You can invoke Sub-GHz transmissions directly in firmware, or using `.sub` files.
- `.sub` file format supports raw AM/FM modulation plots (Raw IQ) or pre-parsed protocols like KeeLoq.

## 4. BadUSB / DuckyScript
Drop standard `Ducky Script 1.0/2.0` `.txt` files onto the MicroSD card under `badusb/`.
```text
DELAY 1000
GUI r
DELAY 200
STRING cmd
ENTER
DELAY 500
STRING echo "Hacked" > proof.txt
ENTER
```
