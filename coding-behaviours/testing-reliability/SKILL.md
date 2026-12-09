---
name: testing-reliability
description: "Review redundant tests, weak assertions, misleading doubles, and mutation results. Use when deciding which tests to keep or combine, diagnosing flaky CI and brittle fixtures, or checking whether a green suite can detect a specific defect."
license: MIT
compatibility: "Language-agnostic testing guidance. Pair with python-testing, c-testing, cpp-testing, golang-testing, rust-testing, or asm-testing for concrete commands."
metadata:
  author: AeonDave
  version: "1.5"
---

# Testing Reliability

Make tests detect the behavior they claim to cover and make failures attributable. Use this skill to repair the test signal; `test-driven-development` owns the test-first implementation loop.

## Review the value of a test

- Name the contract and a plausible violation. Trace the fixture far enough to reach that decision. Derive the expected outcome from the contract or independent evidence. For example, malformed YAML cannot establish whether a validator rejects a **valid YAML list** in a string field.
- Compare the nearest existing case: input, observation, and boundary. Share a table when setup and assertion are the same and rows distinguish meaningful inputs. Keep separate cases when the failure needs different evidence, such as bytes emitted by a subprocess versus text captured in memory.
- Before pruning, identify the surviving check that catches the same failure at the required boundary, or establish that the behavior is obsolete. An old build passing is expected for compatibility and characterization tests. If the unique protection is unclear, try one relevant fault in isolation and compare the results.

## Reliability workflow

1. Identify the claimed behavior and the misleading result. Preserve the failure evidence or demonstrate a missed defect with the smallest relevant test selection; a local pass does not invalidate a CI failure.
2. Investigate the relevant source of uncertainty: assertions, test doubles, fixture lifecycle, time, randomness, filesystem/network state, locale, order, or concurrency. Use `systematic-debugging` when failure attribution or the product defect remains unclear.
3. Correct that cause. Strengthen an assertion, isolate/reset owned state, repair synchronization, or replace an inaccurate double as needed; do not apply every technique to every test.
4. Check sensitivity to the defect and preservation of valid behavior. For a double, check the part of the collaborator's contract that matters; choose a real dependency, fake, stub, or mock according to the test's scope and control needs.
5. Run focused checks and relevant broader tests. Repeat or vary order/schedules when investigating a flake, with a bounded diagnostic purpose; do not rerun until a convenient green result hides failures. Use `verification-before-completion` for final coverage and freshness.

## Anti-patterns to remove

- Testing incidental internal calls instead of the required behavior or interaction contract.
- Partial mocks that silently omit important side effects.
- Sleeping for async behavior instead of waiting on a condition.
- Shared mutable fixtures that couple tests by order.
- Golden outputs updated without reviewing semantic changes.
- Coverage-only tests that assert nothing meaningful.

## Offensive testing focus

- Exploit harnesses must prove primitives, not just crash/no-crash.
- Fuzz reproducer tests must pin seed/input and minimized artifact.
- Network tooling tests should use captured transcripts, local test servers, or protocol fakes.
- Evasion tests must distinguish telemetry absence from collection failure.

## Resources

Load on demand:

- [references/testing-anti-patterns.md](references/testing-anti-patterns.md) — load when diagnosing mock/timing failures, coverage without useful assertions, or mutation results.
- [references/numerical-and-scientific-tests.md](references/numerical-and-scientific-tests.md) — load when a numerical test flakes, a tolerance must be derived and justified, NaN/inf handling or closeness criteria matter, or a numeric baseline changed.

Scripts:

- `scripts/find_polluter.py` — runs matching test files separately and reports the first that leaves a watched filesystem path present. It does not detect in-memory state, changes to existing files, or interactions requiring a sequence of test files; inspect command failures before interpreting a clean result.
