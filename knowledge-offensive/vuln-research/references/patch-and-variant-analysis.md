# Patch-diff and variant research

Load when a patch or established root cause provides a lead for comparing revisions, testing a fix, or finding related instances.

## Explain the semantic change

1. Identify the exact before/after revisions or binary builds and configuration. For pairs selected from a package or binary index, record the selection basis and verify the product branch, architecture, and relationship to the fix. The nearest older version or a fallback pair is only a lead; it may not bracket the fix ([PatchWatch pair selection](https://github.com/originsec/patchwatch/blob/5a221622b587a80ed967ebf3fa656f51467f378d/crates/patchwatch/src/winbindex/client.rs#L116-L172)). Check whether compiler, dependency, feature, or packaging differences could explain the comparison.
2. Separate security-relevant changes from formatting, relocation, compiler output, and unrelated refactoring. Preserve meaningful constants, sizes, signedness, and comparison conditions; normalization can erase the fix itself. A small diff or added check alone does not establish a security correction ([SPAIN, §§II–III, V](https://songfu1983.github.io/publications/icse17.pdf)).
3. State the old assumption, the changed check/state transition, the input or sequence that distinguishes them, and the property the patch appears to enforce. Trace from the triggering input to the changed operation, across functions when needed. Include relevant added/deleted functions and changed call sites: a fix may move into a new helper omitted from a modified-function shortlist. Read callers, tests, accepted/rejected paths, and check ordering before treating the patch as sufficient.
4. Apply the same relevant normal and suspect cases to both revisions when executable. Verify that the case reaches the intended path: a fixed build failing during setup or rejecting every input does not demonstrate a correct fix.
5. Keep a patch-derived hypothesis separate from a demonstrated vulnerability. If builds cannot be reproduced, preserve the static argument and the exact missing comparison.
6. Read a security fix for the bug it adds: a width or signedness change to a size, count or index variable is a new hypothesis, not refactoring. Recompute every expression it feeds and test the fixed build at each wrap point.
7. When only the fix is known, bisect releases with the PoC to the first vulnerable release, then diff it against its predecessor: the introducing change is usually a refactor that dropped one predicate, and that diff names the lost condition and the sibling checks left in the pre-refactor form. Record "introduced in Y" next to "fixed in X"; it bounds the affected-version claim and the twin search.

## Reproduce the bug from the patch

When source and a build are available, the fix commit defines both sides of the experiment.

1. Build the parent of the fix commit as the target and the fixed commit as the control, from the same configuration. Keep a code index or an editor-free browsing tool at hand; the work is reading the changed function, its callers and the data it owns.
2. Drive the reproduction by the cheapest method that can reach the path: directed fuzzing to the patch area, or an agent with code browsing, a VM console and a debugger. For the Linux kernel numbers and tool sets, load [kernel fuzzing and reproduction](../../../offensive-techniques/fuzzing-technique/references/kernel-fuzzing-and-reproduction.md).
3. Accept the PoC when it triggers on the parent build after a reboot and does not trigger on the fixed build. A crash that depends on debugger-forced state (a forced return value, patched memory) demonstrates the primitive, not the trigger; ask for the uninstrumented version.
4. For an agent-produced PoC, record whether the bug predates the model's knowledge cutoff and compare rates on both sides before crediting the method.
5. When a PoC stops working after an update and the sink binary is unchanged, carry it across the API rename by boundary replay instead of restarting: on the old version break at the driver-call boundary and copy the whole input structure; on the new version break at the successor API's equivalent boundary and overwrite the input with the copy. A crash proves the sink persisted and only the API moved; then reverse backward from the old arguments to the parameter now carrying the field. The replay is debugger-forced state as in item 3; the uninstrumented trigger is separate work.

## Check the patch in another binary

Use when source or version labels cannot establish whether a target build contains the relevant correction.

- Bind the old, fixed, and candidate artifacts to their own build identities. Locate corresponding functions with available structural, call, string, and data-flow evidence; inspect block correspondence in context, especially for duplicated code.
- Compare the candidate's patch-relevant conditions and operations against **both** old and fixed versions. Whole-function similarity can remain high after a small security fix; use it to locate candidates, then inspect the changed region and its paths ([BinXray, §§2–3, 4.6](https://chenbihuan.github.io/paper/issta20-xu-binxray.pdf)).
- Assess semantic equivalence on the relevant paths, including alternative fixes and backports. Check that the enforcing condition protects the relevant operation on the path under examination. A moved or rewritten guard need not resemble the original patch.
- Report evidence matching the old behavior, matching the correction, or unresolved/mixed. A missing function or ambiguous mapping is not proof that the patch is absent. Record compiler/architecture differences, inlining, or unrelated changes that prevent a reliable comparison.
- Keep patch presence, reachable vulnerable behavior, and impact as separate conclusions. Validate behavior when possible; a local match does not establish the status of other callers, components, or variants.
- Diff every upstream release, not only advisory-backed ones: a fix can ship in a routine release before any advisory. Treat unexplained bounds checks, type changes or new validation helpers in a release diff as leads without a CVE, and map which deployed versions lack it.
- Firmware release trains, diffed release against release on the extracted trees, are the same source of silent fixes: a file changed with no changelog entry is a lead; read the change, then test the old behaviour on the target's version.

## Search the root-cause family

Start from an established instance. Describe the mechanism independently of its spelling: for example, validation before a meaning-changing transformation, inconsistent ownership checks across entry points, or a lifetime assumption that fails on one error path.

- Calibrate the search against the known instance and a guarded look-alike. If the known instance is absent, inspect search coverage and the model before drawing conclusions ([Trail of Bits, variant analysis](https://github.com/trailofbits/skills/blob/470419e16f97e112d01fc32f4898aea1755015d9/plugins/variant-analysis/skills/variant-analysis/SKILL.md)).
- Generalize one relevant dimension at a time: alternate callers, duplicated implementations, other consumers, types, state transitions, or boundary conditions. Choose structural, data-flow, binary, or textual search according to the question and available tools. For repeated searches over decompiled binaries, load [binary-query.md](../../../offensive-techniques/reversing-technique/references/binary-query.md) for extraction and compiled-pattern calibration; justify each constraint by the mechanism and establish coverage before interpreting a negative result.
- Parser root-cause families to grep once the mechanism is known (both in Apple `secasn1d.c`): (1) unit-switching lengths — a value accumulated in bytes and reinterpreted in bits (`item->Length = (item->Length << 3) - state->bit_string_unused_bits`, then used as a copy offset; CVE-2016-1950, fixed by computing the offset as `Length >> 3`, converting the piece to bits and checking both overflows): grep decoders for `<< 3` or `>> 3` on a field also used as a copy offset; (2) empty-element shortcuts that reset the aggregate destination (`item->Data = NULL; item->Length = 0`) and jump the state machine — CVE-2021-30737 was "addressed by removing the vulnerable code", which rejects "An empty bit string with some unused bits".
- Re-test a helper flaw alone on the post-fix build: a shortcut a write-up needs only to reach the primary bug can be an independent, unpatched bug. The empty-BIT-STRING shortcut above is still present at Security-57337.40.85 (the CVE-2016-1950 fix level) and gone only at Security-59754.140.13. Tag pairs for the diff: [binary-diffing.md](../../../offensive-techniques/reversing-technique/references/binary-diffing.md#category-6-apple-open-source-release-acquisition-source-diff-per-os-version).
- Record included revisions/files and exclusions, ignored paths, unresolved calls, and model assumptions. Compare semantic matches, not just counts or line numbers.
- For each candidate, re-establish input control, reachability, the failed invariant, and effect. Shared syntax does not make two vulnerabilities equivalent; a correct caller or postcondition may distinguish them.
- A successful fix for the original trigger does not establish completeness. Test other ways to violate the same property and relevant adjacent boundaries; distinguish a missed variant from a separate cause.

### Source-level twin search

Read each added fix line as one assumption, then look for the sibling that did not receive it. Running example: the CVE-2024-1085 fix changed `nft_is_active(net, ext)` to `nft_is_active_next(net, ext)` in `nft_setelem_catchall_deactivate`.

1. `git show <fix>`; each added line names the predicate or field the fix introduces (`git show <fix> | grep '^+[^+]'`).
2. `ctags -R <subsystem>/` writes `tags`; `grep -E '<base>.*(deactivate|destroy|free|abort)' tags` lists the sibling `_deactivate`/`_destroy`/`_free`/`_abort` functions that share the object type or operation family.
3. weggli: `_` matches any AST node, so `weggli 'nft_is_active_next(_, _)' <file>.c` lists the callers that carry the fix and `weggli -R 'func=^nft_is_active' '$func(_, _)' <dir>` lists old and new predicate callers together ([README](https://github.com/weggli-rs/weggli)). Exclusion is native: a `not:` sub-query (`{not: $fv==NULL; not: $fv!=NULL *$v;}`) or a `!=` regex on a variable (`weggli -R 's!=^size$' 'memcpy(_,_,$s);'`).
4. `git grep -n 'nft_is_active(' -- <dir>` lists the sites still on the old predicate; decide each one.
5. When the fix changes a row of an annotation or operator table rather than a call site, enumerate the table, not the callers: `git show <fix> -- <table>` names the column that changed, and `grep -n '<annotation>' <table>` lists every row still carrying it. For each row follow `Lower<Op>` to its builtin or runtime callee and classify it as in the [invariant-mode audit](../../../offensive-techniques/source-review-technique/SKILL.md#invariant-mode); rows whose callee can run user code or mutate an argument are the twins. Resolve callees at the revision under review: annotation names change when the effect model is reworked.

Two incomplete-fix flavours:
- (a) a twin missed: the CVE-2020-27194 fix touched `scalar32_min_max_or` only; `_and`, `_or` and `_xor` followed 7 months later as CVE-2021-3490 ([kernel.md](../../../offensive-ctf/pwn-ctf/references/kernel.md#ebpf-verifier-bypass-exploitation)).
- (b) the fix removed a guard that was hiding an older bug: the CVE-2023-4244 series removed the nftables element busy mark ([a2dd0233cbc4](https://github.com/torvalds/linux/commit/a2dd0233cbc4)), and `nft_setelem_catchall_deactivate` then double-freed the catch-all element because it tested `nft_is_active` (current generation) instead of `nft_is_active_next`: CVE-2024-1085, fixed by [b1db244ffd04](https://github.com/torvalds/linux/commit/b1db244ffd04), whose `Fixes: aaa31047a6d2` (2021-04-27) predates the removal (2023-08-09). A later CVE whose `Fixes:` tag predates the earlier fix is (b), not a twin.

### Structural queries on kernel C

State the structural question in words first; the query only scales it. Before reading an empty result as "no twins", check three AST limits:
- Macros: `container_of`, `list_for_each_entry`, `READ_ONCE` and generation-mask helpers expand away the intent. On preprocessed output a generation check is an integer compare; on raw source it is an opaque call; match one layer deliberately.
- Type erasure: `void *` and `union` members hide pointee size. `union { u32 u32; u16 u16; } *d` strides 4 and the index arithmetic is type-correct C, so no type-respecting query flags the out-of-bounds access; the CVE-2023-35001 fix ([caf3ef7468f7](https://github.com/torvalds/linux/commit/caf3ef7468f7), in 6.4.4) replaced it with `u16 *s16, *d16`.
- Indirect dispatch: `file_operations`, BPF helper tables and io_uring per-opcode issue/cleanup pointers resolve at run time; data-flow stops at the table. Enumerate the table's targets by hand.

### Twin triage

- Before building a PoC for a twin, trace a user-reach path, unprivileged entry first (io_uring, bpf, netlink), and confirm the unpatched path exists in the target build (`CONFIG_*` gating).
- Escalate a twin in a different file from the patched function: the CVE-2023-2598 fix touched only `io_uring/rsrc.c`, and untouched `io_uring/kbuf.c` later produced CVE-2024-0582 ([kernel.md](../../../offensive-ctf/pwn-ctf/references/kernel.md#io-uring-provided-buffer-ring-stale-user-mapping-cve-2024-0582)).
- Abandon: a `static` single-caller function that handles no attacker data; `__init` code; a path disabled by default; a patch whose text already names the candidate.

Choose the stopping point by unresolved evidence and useful search yield, not a fixed match count or noise percentage.

## Retain the result

Keep the original cause, search/query version and coverage, minimal before/after comparison, and each candidate's disposition with evidence. Separate confirmed related instances, ruled-out look-alikes, and unresolved candidates. Name the residual condition when a patch is incomplete; do not infer novelty or a CVE assignment from a new match.
