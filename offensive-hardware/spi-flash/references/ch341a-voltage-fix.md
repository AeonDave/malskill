# CH341A supply and signal levels

Check both supply and signal levels before attaching a 1.8 V or 3.3 V device. Identify the programmer board revision and flash part number first.

## Black socket board documented by flashrom

On the documented design, a regulator supplies the socket at 3.3 V while the CH341A runs from 5 V. Its outputs can approach 5 V and exceed the flash input ratings. Reading 3.3 V at the socket does not establish signal compatibility. Board color and jumper positions alone do not identify the circuit.

The [flashrom board diagram](https://github.com/flashrom/flashrom/blob/main/doc/supported_hw/supported_prog/ch341ab.rst) shows the required supply connections for that revision. Confirm the socket supply and signal swing on the target side with the flash disconnected. Compare both with the part's datasheet before attaching it.

## 1.8V targets

A 1.8 V target needs a compatible supply and signal levels. For a fixed 3.3 V programmer, use an adapter that provides both regulation and logic-level translation. A regulator on VCC alone leaves the signals at the programmer's voltage.
