---
name: source-review-technique
description: "Find vulnerabilities by reading source code, ideally with a build to run inputs against: taint from attacker input to dangerous sinks, and logic bugs that break a program-specific invariant (authorization, check-then-use, verifier, compiler or type-checker soundness), each proved with a concrete triggering input."
license: MIT
metadata:
  author: AeonDave
  version: "1.2"
---

# Source review technique

Find vulnerabilities by reading source, and prove each one with an input that triggers it on the built target. Choose the entry point by whether the bug class has a general signal:

- **Taint mode** for injection-class bugs, where attacker data reaching a known sink is the defect. Start from sinks.
- **Invariant mode** for logic bugs: behavior the language and runtime allow but this program must not show. No sanitizer, crash or sink flags them; the oracle is an invariant specific to the program. Start from intent.

## Review with the code and a build

Work with the source tree, a build and the ability to run inputs, choosing tools per hypothesis. Review the tree directly; every claim must end in a concrete input or operation sequence that shows the violation on that build, and a claim without one is a lead, not a finding. Without a build (leaked, partial or decompiled source), report the traced path as a static candidate and name the runtime check still missing.

Do not make a fuzzer or symbolic-execution harness built from guessed assertions the discovery path for logic bugs: in [Anthropic's comparison](https://www.anthropic.com/research/finding-logic-bugs) such harnesses found nothing without the invariant, and with it they only confirmed what the agent had already spotted by reading. Use a harness to explore an invariant already stated, or with a differential oracle that needs none.

## Scale attention over a large tree

When the tree is too large to read, rank relatively instead of classifying each line yes/no: a single-shot "is this a free?" flags almost everything. Rank free and use sites separately, then pair:

1. Emit one record per line from an AST parser and shuffle.
2. Give the model 5 items per request and ask for a descending relevance order; run at least 10 trials, apply a one-sided t-test per item and keep p <= 0.0001.
3. Keep only pairs whose enclosing functions are the same or one call-graph hop apart.
4. Rank the survivors in rounds with more reasoning tokens per round, carrying items with p < 0.5.

On one ksmbd tree (19,405 lines, 6.15-rc2) with one model, this kept 121 free and 680 use sites, cut 82,280 pairs to 1,219, and flagged the CVE-2025-37778 pair (`fs/smb/server/smb2pdu.c:1606`, `:1910`) in 10 of 10 runs.

## Taint mode

1. **Map sinks and sources.** Sources: HTTP requests, CLI arguments, file reads, database results, IPC. Sinks: `exec`, `system`, query builders, `eval`, deserializers, `UnsafeCell`, memory allocators. Enumerate every sink call site with `rg`, `semgrep`/`opengrep` or the IDE's usage search; load [references/bug-classes.md](references/bug-classes.md) when choosing sink patterns for a language or framework.
2. **Trace each consequential sink backward** to the origin of its arguments, across files and calls, and decide whether an attacker controls them. Find the validators, sanitizers and middleware on that path and check what they actually reject. With only a binary, run the same sink-backward trace on the decompiler's mid-level IL in SSA form (memory versions for pointer flow); procedure in [vulnerability-hunting.md](../../offensive-techniques/reversing-technique/references/vulnerability-hunting.md).
3. **Report only a continuous path** from source to sink, with file, line and variable at each step and the conditions an attacker must meet to reach the sink. A dangerous API alone is not a finding. For a sink inside a third-party framework, check how the application calls it; when the application code is sound, open the authentication library's persistence and session lookups (cookie decode, token lookup type) — the defect can sit in the library's defaults.

## Invariant mode

1. **List the invariants before hunting.** For the component under review, write what must stay true, one line each, with its source: spec or RFC, documentation and comments, assertions and tests, names and types, commit messages and past fixes, and how the code treats sibling cases. When the user, a spec or the tests name invariants, start there: a named invariant leaves only the input to build, and finding which invariant the code breaks is the costly step. Recurring shapes:
   - The object used is the object checked: nothing changes it between check and use, and a caller-writable source is copied once, then checked and used from the copy (an image verified over DMA, then fetched again from the same caller-writable staging area).
   - A trust decision rests on an attribute the caller cannot set (a macOS daemon trusting sandboxed callers, when any process can sandbox itself).
   - A privileged operation stays inside the scope the caller is entitled to: path, account, tenant, memory region.
   - An operation that must happen once, in order or within a limit still does under repetition, reordering and concurrency (single-use tokens, workflow steps, balances, quotas).
   - An analysis (verifier, type or borrow checker, policy engine, parser) never accepts an input that violates the property it exists to enforce.
   - An object submitted to an asynchronous API has exactly one owner after each return code. Enumerate the callee's codes and the request flags that select them: queued (`-EINPROGRESS`), queued as backlog (`-EBUSY` from `crypto_enqueue_request()` when `MAY_BACKLOG` is set), rejected (`-ENOSPC`). A caller that completes the request on anything but one "pending" code frees an object the callee still holds. Sibling code that handles the other code shows what the missing branch looks like.
     - The shape is a use-after-free only when `CRYPTO_TFM_REQ_MAY_BACKLOG` reaches `crypto_enqueue_request()`: in GCM `gcm_hash_len_continue()` carries flags 0, so a full queue returns `-ENOSPC` and the same `!= -EINPROGRESS` check is benign; in krb5enc `krb5enc_dispatch_encrypt()` copies `aead_request_flags(req)` and an AF_ALG AEAD `recvmsg()` sets `MAY_BACKLOG`, so there it is a real use-after-free (Linux 6.15 to 7.0 inclusive; fixed by `2ef3bac16fb5` and `3bfbf5f0a99c`, in 7.1, stable 7.0.2 and 6.18.25). When the first match is unreachable, search the other users of the primitive for one where the flag reaches the enqueue, and prove each with a queue-saturating trigger.
   - A rule applies only under the conditions that make it true (width, signedness, type, state). Sibling rules that already check those conditions show what a missing check looks like (a null-check shortcut written for 64-bit compares, applied to a 32-bit compare).
2. **Break the invariants that guard consequential operations.** Find the path, input or interleaving that violates each one, build that input, run it, and compare the result with the secure behavior.
3. **For a component with a property that must hold for every input** (a verifier, type checker, compiler pass, authorization or sandbox policy, secure-boot or update flow), write an informal correctness proof: the theorem the component should satisfy, definitions, assumptions, and the lemmas the theorem needs, each tied to the code meant to discharge it. The proof need not be correct; its purpose is to surface claims. Every lemma the code does not discharge is a candidate counterexample: build the input that realizes it.
   - For an optimizing compiler's effect model, treat each annotation as a lemma: an operator marked without side effects must not, on any lowering path, reach a builtin or runtime function that runs user code or changes an argument's observable representation. Audit the operator table row by row — follow each `Lower<Op>` to its callee and classify it pure, allocating only, or able to run user code or mutate an argument — not the call sites alone. Oracle (V8 6.9, `d8 --allow-natives-syntax`): `%DebugPrint(o)` before and after the operation; `Object.create(o)` on a first-time prototype with fast properties turns `[FastProperties]` into `[DictionaryProperties]` ([objects.cc](https://github.com/v8/v8/blob/6.9.427.19/src/objects.cc)), and a later check that assumed the old representation is then removed. A fixed row means the sibling rows still carrying the annotation are the twins ([patch and variant analysis](../../knowledge-offensive/vuln-research/references/patch-and-variant-analysis.md#source-level-twin-search)).
4. **Prove with execution**: the unsound program accepted and running, or the privileged effect performed for an unprivileged caller. For an already-fixed bug, a differing result between the vulnerable and fixed revision counts only when the patch changes just that code path. Record expected versus observed behavior and the invariant violated.

## Deliver

For each finding: the violated invariant or the source-to-sink path, file and line references, the triggering input and how to run it (without a build: the static path and the missing runtime check), expected versus observed behavior, and the preconditions an attacker must meet. Load [vuln-research](../../knowledge-offensive/vuln-research/SKILL.md) for minimization, impact and the reproducible report.
