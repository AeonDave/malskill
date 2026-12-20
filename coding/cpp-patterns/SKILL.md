---
name: cpp-patterns
description: "Design or review C++20 and later APIs for ownership, object lifetime, error guarantees, concurrency and portable builds."
license: MIT
compatibility: "C++20 baseline; MSVC, Clang, GCC and MinGW-w64. Check library feature macros before using newer facilities."
metadata:
  author: AeonDave
  version: "1.2"
---

# C++ patterns

Start at the boundary that can fail: a returned view, a resource transfer, a callback that outlives its caller, or a failure halfway through an update. Identify the owner and the last use on normal return, error and cancellation paths.

| Decision | Reference |
|---|---|
| A handle moves, a view escapes or a callback retains state | [Ownership and RAII](references/ownership-raii.md) |
| Define result types, exception guarantees or ABI boundaries | [API design](references/api-design.md) |
| A worker blocks, state crosses threads or shutdown hangs | [Concurrency](references/concurrency.md) |
| Configure warnings, sanitizers, compilation databases or inspect built artifacts | [Tooling and build](references/tooling-build.md) |
| Cite a specific design rule during review | [Core Guidelines](references/core-guidelines.md) |

## Review the contract

- Prefer values and Rule-of-Zero members. Use `unique_ptr` for ownership transfer and `shared_ptr` only when several owners must independently extend lifetime. A reference is required, not nullable; a pointer can express absence. Neither conveys ownership by itself.
- For each borrow, name what invalidates it. A live container can still reallocate. For delayed use, transfer the data or retain the owner **and** guarantee storage stability.
- Choose one failure contract per boundary. Specify what remains valid after a partial update. If failure must leave the original unchanged, build a replacement first and verify that the commit step cannot throw.
- For asynchronous work, identify the cancellation signal, how a blocked worker wakes, and who joins it before shared state is destroyed. Lifetime protection alone does not serialize mutation.

Verify the relevant failure path: force acquisition failure after the first resource, invalidate a backing buffer, or request shutdown while idle. Use `cpp-testing` for fixtures and repeatable regression tests.
