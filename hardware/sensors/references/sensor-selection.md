# Sensor Selection Guide

Choose by what distinguishes a true event from its closest false positive. Check physical coupling, field of view, output range, response time and recovery time on the actual module. For timing and acceptance thresholds use [signal quality](signal-quality.md).

## Practical recommendations by problem

### Detecting impacts / collisions
Prefer:
- a [piezo disc](https://docs.arduino.cc/built-in-examples/sensors/Knock/) coupled to the structure for transient impacts. Check both polarities and peak voltage against the ADC limits. A bleed resistor discharges the disc; do not assume it clamps every impact to the input range.
- vibration modules
- accelerometers / IMUs on the structure

Do not default to microphones in noisy environments.
Do not default to ultrasonic distance sensors when the real need is impact intensity.

### Detecting passage through an exit / gate
Prefer, in order:
1. IR break-beam
2. microswitch / lever switch if the mechanics are controlled
3. ToF only when geometry supports it and extra complexity is acceptable

### Human presence / room automation
- PIR for simple motion
- mmWave for fine occupancy when budget/complexity allow
- reed switch / Hall sensor for doors and windows
- temp/humidity sensors for climate logic

### Robotics / model-making
- ToF or ultrasonic for obstacle distance
- IMU for orientation and movement
- wheel encoders for wheel rotation; wheel slip biases travel inferred from encoder counts
- limit switches for reliable end-stop detection

## Distinguish similar events

- A piezo transient can detect a strike without measuring sustained force. For a held load choose a sensor with a static response and calibrate it in the installed geometry.
- A single beam cannot determine direction. With two spaced beams, decode the order of interruption and recovery. Reject incomplete sequences, simultaneous transitions below timing resolution and reversals rather than forcing a count.
- PIR measures motion. For a room with stationary occupants, compare a presence sensor against actual seating positions and activity outside the zone. Use [home automation](home-automation.md) for vacancy timing and stale readings.
