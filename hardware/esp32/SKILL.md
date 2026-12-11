---
name: esp32
description: "ESP32 programming: Wi-Fi/BLE integration, GPIO muxing, FreeRTOS tasks, and power management."
---

# esp32

Confirm the exact SoC and board. The GPIO and ADC notes below apply to the original ESP32. Core count, radios, strapping pins and peripherals vary across ESP32 families.

## 1. Hardware Overview

- **Voltage**: **3.3V Logic**.
- **ADC**: Dual 12-bit ADCs, but ADC2 cannot be used while Wi-Fi is active.
- **Strapping Pins**: Pins 0, 2, 5, 12, 15 must be at specific logic levels during boot. Avoid using them for inputs if possible.
- **Muxing**: Route peripheral signals to pins that support the required direction. GPIO34–39 are input-only and lack internal pull resistors. Check the board schematic for pins occupied by flash or PSRAM. [ESP32 GPIO restrictions](https://docs.espressif.com/projects/esp-idf/en/latest/esp32/api-reference/peripherals/gpio.html)

## 2. Radio & Network (Arduino Core)

```cpp
#include <WiFi.h>

void setup() {
  WiFi.mode(WIFI_STA);
  WiFi.begin("SSID", "PASSWORD");
}

void loop() {
  if (WiFi.status() == WL_CONNECTED) {
    // Run connected work here.
  }
  delay(100);
}
```

## 3. FreeRTOS Tasks

Use a task when blocking work would delay the main loop. Pin it to a core only when the target and scheduling requirement justify an affinity. [ESP-IDF FreeRTOS task creation](https://docs.espressif.com/projects/esp-idf/en/stable/esp32/api-reference/system/freertos_idf.html)

```cpp
void myTask(void * parameter) {
  for(;;) {
    // Task logic
    vTaskDelay(pdMS_TO_TICKS(100));
  }
}

void setup() {
  xTaskCreatePinnedToCore(
    myTask,   /* Function to implement the task */
    "Task1",  /* Name of the task */
    4096,     /* Stack size in bytes in ESP-IDF */
    NULL,     /* Task input parameter */
    1,        /* Priority of the task */
    NULL,     /* Task handle */
    tskNO_AFFINITY);
}

void loop() { delay(1000); }
```

## 4. OPSEC & Deployments
- Provision device credentials separately from the firmware image. NVS encryption protects data stored in NVS; it cannot protect a password compiled into a sketch.
- Choose a supported wake source (for example a timer or RTC GPIO) and measure sleep current on the assembled board. Regulators, LEDs and USB circuitry can dominate the sleeping SoC.
