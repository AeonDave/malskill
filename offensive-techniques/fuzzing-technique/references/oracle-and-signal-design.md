# Oracle and signal design

## Objective

Define bug signals that are meaningful, reproducible, and low-noise before scaling campaigns.

## Oracle categories

1. **Memory-safety oracles**
   - Signals: invalid read/write, UAF, OOB, corruption.
   - Typical detection path: sanitizer-enabled profiles.

2. **Behavioral/stability oracles**
   - Signals: hang, timeout, OOM, non-termination, service death.
   - Useful for parsers, protocol state machines, and complex allocators.
   - A hang and a wrap-to-zero value are signals, not noise: a solver value that wraps a size register to zero (a `size <= chunk + constant` check that passes because the sum wrapped, so the chunk offset never advances and the decode loop spins) is the finding; solve for the input yielding `2^32 - constant` on a 32-bit register.
   - Keep the input of every timeout: a monitor that adds a timeout on a stalled target discards the only sample that reached the bug. Save the last sample before the stall and replay it before adding the timeout.

3. **Differential oracles**
   - Signals: output mismatch between equivalent implementations.
   - Useful when crashes are rare but logic divergence matters.
   - Pair two implementations of one specification with different designs (interpreter against compiler); a mistake both share stays invisible.
   - Feed valid inputs from a generator (`wasm-smith`: every generated module passes validation), not raw bytes, and fuzz one pair at a time.
   - When a delta debugger cannot parse the input, switch to a syntax-aware reducer that emits only smaller valid modules; the reproducer, not the reducer, decides whether a candidate still triggers.
   - Config-dependent signal: Wasmtime CVE-2026-24116 (x86-64 with AVX, Cranelift) sank an 8-byte `f64.load` into a 128-bit XMM memory operand for `f64.copysign`; with guard pages and signals-based traps on the extra 8 bytes end in a safe trap, with signals-based traps off they are an out-of-sandbox read or an uncaught segfault. Fixed in 36.0.5, 40.0.3 and 41.0.1 (`lower.isle`, PR 12435).

4. **Invariant/property oracles**
   - Signals: violations of explicit properties (idempotency, schema validity, monotonic constraints).
   - Useful for API/data pipelines and format round-trip checks.
   - Assertions inferred in advance rarely include the broken invariant, even when written from the code. For logic bugs, locate and state the invariant through [source review](../../source-review-technique/SKILL.md) first, then fuzz against it.

5. **Exploit-chain oracles**
   - Signals: exact write target/value, saved-frame change, controlled return state, reached pivot, or syscall entry with expected arguments.
   - Useful when fuzzing input sequences, format arguments, heap layouts, or deterministic transformations for an exploitable state.

## Oracle selection rules

- Start with one primary oracle and one secondary oracle.
- Keep oracle outcomes deterministic and machine-checkable.
- Avoid over-instrumentation in every instance; mix high-throughput and high-signal profiles.
- For exploit search, use cheap model conditions only to rank candidates. Replay survivors under a debugger and require the final live postcondition.
- Preserve the full action sequence and process identity for stateful candidates; a terminal input without its setup state is not a reproducer.

## Signal quality checklist

- Failure class is explicit (crash, timeout, mismatch, invariant break).
- Failure can be replayed with same input/sequence.
- Failure bucket can be grouped by stable signature.
- Failure is attributable to target behavior, not harness instability.
- A claimed exploit candidate records the exact target address, observed value, call/return site, and next reached consumer.
- Replay starts from the documented initial state and reaches the same postcondition without debugger-assisted mutation.

## Common pitfalls

- Treating every non-2xx API response as a bug signal.
- Mixing transport instability with target logic failures.
- Using only one oracle type and missing non-crash vulnerabilities.
- Treating search depth, a simulator marker, or partial pointer resemblance as proof of control.
- Stopping at a successful memory write without proving that execution consumes it.
