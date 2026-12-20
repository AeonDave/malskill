# Home automation: state and recovery

Separate a measured state from the decision an automation makes. In [Home Assistant](https://www.home-assistant.io/integrations/binary_sensor/), a binary sensor's device class determines how `on` and `off` are presented. `unknown` and `unavailable` are not synonyms for `off`.

| Observation | Supported inference | Missing evidence |
|---|---|---|
| Reed contact changes | Door opened or closed after polarity mapping | Who crossed, direction or room count |
| PIR fires | Motion detected in its field of view | Still occupancy or vacancy after silence |
| Doorway beam interrupted | Passage candidate | Direction or number of people in a group |
| Leak probe changes state | Contact at the probe location | Absence of water elsewhere |

## Occupancy example

Keep the raw `binary_sensor` for motion separate from derived occupancy. Refresh a vacancy deadline on each valid motion event. Before clearing, check for a later observation, an independent presence signal and sensor availability. If motion is the only input, label the result as a timeout estimate rather than confirmed vacancy.

Test a stationary occupant, a second motion event just before expiry, loss of the sensor while active and a restart during the hold period. On restart, recover a persisted deadline or wait for fresh evidence. Home Assistant [trigger `for` intervals](https://www.home-assistant.io/docs/automation/trigger/) reset on restart or automation reload.

## Transport failures

For [MQTT binary sensors](https://www.home-assistant.io/integrations/binary_sensor.mqtt/), separate state from availability. A retained message can restore an old state immediately after subscription. Track freshness independently. Use expiry only if the publisher refreshes the state on a known cadence; a healthy change-only contact can be silent for days.

Choose the actuator's response to missing data independently from the displayed state. For example, a lost leak probe should raise a sensor fault, not emit a dry transition.
