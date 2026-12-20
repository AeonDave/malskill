# Diagnose false and missed sensor events

Log sample time, raw input, candidate state, accepted state and emitted event together. If the event is absent from the raw trace, check alignment, coupling, saturation, sensor update period and acquisition gaps before changing the filter.

## Digital transitions

Normalize active-low inputs once at the hardware boundary. For a bouncing contact, accept a candidate only after it has remained unchanged across observations for the debounce interval. Initialize from the first valid reading so a held input at boot sets the level without inventing an edge.

```cpp
#include <stdint.h>

struct Contact {
    bool stable, candidate;
    uint32_t since;

    Contact(bool first, uint32_t now)
        : stable(first), candidate(first), since(now) {}

    bool rising(bool active, uint32_t now, uint32_t dwell) {
        if (active != candidate) {
            candidate = active;
            since = now;
        }
        if (candidate == stable || uint32_t(now - since) < dwell) return false;
        stable = candidate;
        return stable;
    }
};
```

Call on **both** levels with a monotonic millisecond counter. The unsigned difference handles rollover when elapsed time is less than one counter cycle. After a gap that could hide a transition, reinitialize from a valid observation rather than counting the gap as observed stability.

- A held input emits once. A second event requires a stable release and a new stable assertion. Use `stable` for state, not the return value.
- A pulse shorter than the largest polling gap can be missed entirely. With a maximum gap `G` and dwell `D`, budget up to `G + D + G` from the physical change to acceptance: first observation, dwell, then confirmation. Check the inactive interval too. For short pulses use capture hardware or a latched event rather than switch debounce.
- A cooldown suppresses **all** events during its window, including real ones. Use it only when the minimum valid separation permits it.

[Arduino debounce](https://docs.arduino.cc/built-in-examples/digital/Debounce/) · [Counter type and wrap](https://docs.arduino.cc/language-reference/en/functions/time/millis/)

## Analog and multi-zone signals

- For an increasing signal, enter at `x >= high` and clear at `x <= low`, with `low < high`. Hold the previous state between thresholds. Select both from measured idle and active distributions. If they overlap substantially, improve placement or conditioning before adding delay.
- Update a drifting baseline only on confirmed idle samples. Following a sustained event with a rolling baseline can make it disappear. Treat clipping as a range problem, not an amplitude measurement.
- Compare zones over the same time window using calibrated units. If the leading readings are closer than measurement uncertainty, report an ambiguous event instead of choosing the first channel sampled.
