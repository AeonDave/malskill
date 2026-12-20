---
name: sensors
description: "Choose and integrate sensors for embedded systems, robotics and home automation. Diagnose false triggers, missed pulses, unstable measurements and ambiguous occupancy."
license: MIT
metadata:
  author: AeonDave
  version: "1.1"
---

# Sensor selection and integration

Define the observation before choosing hardware. A switch provides a level, a crossing counter needs an edge, and occupancy is an inference over time. Specify the shortest valid event, closest valid pair, maximum response delay and which mistake costs more: a missed event or a false alarm.

| Task | Load |
|---|---|
| Compare sensing mechanisms, mounting and environmental limits | [Sensor selection](references/sensor-selection.md) |
| Separate bounce, noise, drift, missed samples and duplicate events | [Signal quality](references/signal-quality.md) |
| Model occupancy, restarts or unavailable readings in automations | [Home automation](references/home-automation.md) |

## Integration contract

1. Match the sensor to the measured quantity. State what the output cannot establish and which environmental change would invalidate the choice.
2. Record the exact module, supply, output voltage range, active polarity, pull-up rail and interface. Check the module schematic: a regulator on the supply does not guarantee level shifting on the signal. For board pin and bus conflicts use `arduino` or `esp32`.
3. Compare sensor response and update timing with the worst gap between reads, including logging, display refresh and network stalls. Faster polling cannot recreate a pulse the module suppressed.
4. Define startup, re-arm and loss-of-signal behavior. Expose both the raw observation and derived state during bring-up. Decide explicitly whether an already-active input at boot counts as a new event.

## Acceptance check

Record timestamped raw readings and independently marked events at the intended mounting location. Include a quiet interval, a realistic disturbance, a minimum-duration event, a closely spaced pair and a disconnect. Tune on one trace and replay another. Report misses per expected event, duplicates, false triggers per observation time and worst observed delay. A bench trace does not establish field reliability.
