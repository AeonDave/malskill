# Query decompiled code as data

Load when one structural question must run over many functions or builds: a binary variant search, a patch-presence check, a type-layout shortlist, or a build-assurance comparison. For function matching and symbol recovery first, load [binary-diffing.md](binary-diffing.md).

## Choose the representation

| Question | Representation |
|---|---|
| Call argument shape, expression nesting, field offsets | Decompiled tree or typed intermediate language (IL) |
| Callers, imports, strings and cross-references | Relational queries over the analysis database |
| Whether a value reaches an operation, or a guard protects it | Data-flow/control-flow analysis; a textual or tree match is only a lead |
| Register state, folded-away operations, actual execution | Instructions and [dynamic analysis](dynamic-analysis.md) |

Decompiler output reduces instruction-level variation but does not make patterns architecture-independent: widths, ABI, optimization, inlining and recovered types still matter. Correct function boundaries, prototypes and types before extraction; preserve the analysis database and regenerate the query database after corrections.

For an untyped binary with no recovered types, query the instruction text directly. To find the writer of an unknown field, grep the disassembly for the constant or displacement the driver's check uses and drop stack-relative stores, which are noise: `grep 'STR ' <disasm> | grep '#<disp>' | grep -v SP` (IDA mnemonics; adjust case and separator for `objdump`). Follow the hit to a string naming the owning object. Name a struct from the parser's type switch: a field compared against a small set of type constants is the type tag. Confirm the model by a probe before relying on it — edit that input field and watch the store or the probed object change.

Record artifact hash/build ID, architecture, tool and extractor versions, query revision, and extraction failures. Keep a database per artifact. A failed or partial extraction must remain distinguishable from a successful query with no matches.

Resolve the project's configured launcher or tool resolver before declaring an engine unavailable. A missing command on the caller's `PATH` says nothing about a configured native, container, remote or WSL runtime. Verify tool and dependency versions inside the selected runtime, and pass input, script, project and output paths as parameters mapped for that route.

## BinQL: persistent queries over Hex-Rays ctree

Use [BinQL](https://github.com/thalium/binql) when IDA Pro with the target architecture's Hex-Rays license is available and the same query will run repeatedly. Check the upstream support matrix for the installed IDA/CodeQL pair. BinQL's `binary` library has its own schema; `import binary` does not provide the standard C/C++ data-flow libraries.

With a supported CodeQL bundle and `uv` installed, run from the BinQL checkout:

```bash
git clone https://github.com/thalium/binql
cd binql
uv run extractor/manage.py install
uv run extractor/run.py --ida /path/to/ida --binary ./target --database ./databases/target
# Reuse saved annotations/types:
uv run extractor/run.py --ida /path/to/ida --binary ./target.i64 --database ./databases/annotated
# Separate databases, bounded parallelism:
uv run extractor/run.py --ida /path/to/ida --binaries ./a ./b -j 2
```

- `manage.py install` writes `binary/` and `qlpacks/` beside the CodeQL executable; use a writable installation and reinstall after updating BinQL.
- `--no-decompile` skips the batch decompilation pass. Use it only when the saved analysis is suitable; it does not repair missing analysis.
- `IDA_LICENSE` selects a license file; `-a` permits automatic relaunch with a suitable `.hexlic`. A missing architecture license is an extraction failure, not a clean result.
- Type `s` then Enter to stop after the current function and save the IDB; `Ctrl+C` does not provide that save path. A stopped extraction is incomplete.
- A changed `binary.dbscheme` requires re-extraction from the saved IDB. Pin the extractor and query pack alongside results. These behaviors are documented in the [upstream usage guide](https://github.com/thalium/BinQL/blob/76e78ad9f44f10f767795ec4d39cae94134d5b6c/README.md).

Create `my-queries/qlpack.yml`:

```yaml
name: me/my-queries
version: 1.0.0
dependencies:
  thalium/binary: "*"
```

This example finds `memcpy` calls whose third argument is not represented as a `Literal`; it does not establish attacker control, a variable runtime value, or a bounds error. Casts and folded expressions need review.

```ql
import binary
from FunctionCall call, CallArgument size
where call.getTarget().hasBaseName("memcpy")
  and size = call.getArgument(2)
  and not size instanceof Literal
select call.getEA() as address, call.getEnclosingFunction().getName() as caller,
  call.getTarget().getName() as callee, size.getEA() as argument_address
```

```bash
codeql query run -q my-queries/memcpy.ql -d databases/target
uv run extractor/manage.py docs
```

`hasBaseName()` removes BinQL's `ext_` import prefix; it does not normalize every platform's symbol decoration. Check imported versus local functions with `isExternal()`. Use `getChild(n)` when the installed library lacks a named accessor. `getEA()` returns a hexadecimal string for navigation; inspect the installed accessor types before doing address arithmetic or comparisons. Inspect generated library docs before extending a query ([call/argument API](https://github.com/thalium/BinQL/blob/76e78ad9f44f10f767795ec4d39cae94134d5b6c/qlpack/1.0.0/thalium/ast/expression/call.qll), [node addresses](https://github.com/thalium/BinQL/blob/76e78ad9f44f10f767795ec4d39cae94134d5b6c/qlpack/1.0.0/thalium/ast/ast.qll)).

For a corpus, use fresh result files and retain the database identity. This Python driver aborts on query/decode errors and uses a CSV parser, so headers and quoted multiline fields survive correctly. A partial output directory after failure is not a completed corpus run.

```python
import csv
import subprocess
import tempfile
from pathlib import Path

databases = sorted(p.parent for p in Path("databases").glob("*/codeql-database.yml"))
if not databases:
    raise SystemExit("No CodeQL databases found")
out = Path(tempfile.mkdtemp(prefix="query-results-", dir="."))
with (out / "all.csv").open("w", encoding="utf-8", newline="") as merged:
    writer, expected = csv.writer(merged), None
    for index, db in enumerate(databases):
        stem = f"{index}-{db.name}"
        bqrs, result = out / f"{stem}.bqrs", out / f"{stem}.csv"
        subprocess.run(["codeql", "query", "run", "-q", "-d", str(db),
                        "--output", str(bqrs), "my-queries/memcpy.ql"], check=True)
        subprocess.run(["codeql", "bqrs", "decode", "--format=csv",
                        "--output", str(result), str(bqrs)], check=True)
        with result.open(encoding="utf-8", newline="") as source:
            rows = csv.reader(source)
            header = next(rows)
            if expected is None:
                expected = header
                writer.writerow(["database", *header])
            if header != expected:
                raise ValueError(f"Unexpected result schema: {db}")
            for row in rows:
                writer.writerow([str(db.resolve()), *row])
        print(f"completed: {db} -> {result}")
print(out.resolve())
```

Keep the per-database files even for zero-row results. Confirm extraction coverage separately: a successful query cannot recover functions absent from its database. Command contracts: [query run](https://docs.github.com/en/code-security/codeql-cli/codeql-cli-manual/query-run), [bqrs decode](https://docs.github.com/en/code-security/codeql-cli/codeql-cli-manual/bqrs-decode).

## Ghidra: query p-code relationships

`getCCodeMarkup()` returns display-token groups, not a C AST with reliable argument/expression nesting. Flattened tokens can shortlist text, but a mask and a `+` anywhere in one function do not establish that the mask feeds the addition. Use `getHighFunction()` for the p-code graph ([DecompileResults](https://ghidra.re/ghidra_docs/api/ghidra/app/decompiler/DecompileResults.html)).

This PyGhidra post-script finds a **32-bit** `INT_AND` with `0xfffffffe` whose output directly feeds `INT_ADD`. It is deliberately narrow: casts, copies, `PTRADD`, wider masks or other equivalent forms require separately justified predicates. Calibrate on the actual compiled controls before using it as a family search.

```python
# mask_add.py
# @category BinaryQuery
# @runtime PyGhidra
import json
from ghidra.app.decompiler import DecompInterface
from ghidra.program.model.pcode import PcodeOp

def mask_add_sites(high):
    sites = set()
    ops = (op for block in high.getBasicBlocks() if block is not None
           for op in block.getIterator())
    for op in ops:
        if op.getOpcode() != PcodeOp.INT_AND:
            continue
        if not any(v.isConstant() and v.getSize() == 4 and
                   v.getOffset() == 0xfffffffe for v in op.getInputs()):
            continue
        output = op.getOutput()
        if output is None:
            continue
        for use in output.getDescendants():
            if use.getParent() is not None and use.getOpcode() == PcodeOp.INT_ADD:
                sites.add(str(use.getSeqnum().getTarget()))
    return sorted(sites)

ifc = DecompInterface()
try:
    if not ifc.openProgram(currentProgram):
        raise RuntimeError("Cannot open program in decompiler")
    with open(getScriptArgs()[0], "x", encoding="utf-8") as out:
        count = 0
        for fn in currentProgram.getFunctionManager().getFunctions(True):
            monitor.checkCancelled()
            res = ifc.decompileFunction(fn, 60, monitor)
            high = res.getHighFunction() if res.decompileCompleted() else None
            row = {"record": "function", "function": str(fn.getEntryPoint()), "name": str(fn.getName()),
                   "status": "ok" if high is not None else "unresolved",
                   "message": str(res.getErrorMessage() or "")}
            row["sites"] = mask_add_sites(high) if high is not None else None
            out.write(json.dumps(row) + "\n")
            count += 1
        out.write(json.dumps({"record": "complete", "functions": count}) + "\n")
finally:
    ifc.dispose()
```

```bash
mkdir -p ./projects
/path/to/ghidra/support/pyghidraRun -H ./projects Scan \
  -import ./target -scriptPath ./scripts -postScript mask_add.py ./mask-add.jsonl
```

Place the script in `./scripts`; use `pyghidraRun.bat` on Windows. The explicit `@runtime PyGhidra` selects CPython when multiple Python providers are installed. Use a fresh output filename for each run and retain the headless log: a missing final `complete` record means the run is partial, even if the launcher exits successfully. The completion count covers enumerated functions, not undiscovered code; review every `unresolved` row. Keep the project for correcting types and rerunning against the same analysis. Launch prerequisites and `-process` reuse: [headless analysis](../../../offensive-tools/rev/ghidra/references/headless-analysis.md).

Iterate the decoded basic blocks and check descendant block membership. Do not filter decompiler-produced operations with `isDead()`: decoding can attach an operation to a block without clearing that bookkeeping flag. Block membership establishes representation coverage, not runtime reachability ([PcodeSyntaxTree decoding](https://github.com/NationalSecurityAgency/ghidra/blob/Ghidra_11.4.2_build/Ghidra/Framework/SoftwareModeling/src/main/java/ghidra/program/model/pcode/PcodeSyntaxTree.java), [PcodeBlockBasic](https://ghidra.re/ghidra_docs/api/ghidra/program/model/pcode/PcodeBlockBasic.html)).

## Binary Ninja: visit nested HLIL expressions

Use `HighLevelILFunction.traverse()` to inspect calls nested in assignments, returns and other expressions. Checking only top-level `.instructions` for `HLIL_CALL` misses such calls. Resolve the callee by its address or symbol metadata, not by stripping underscores from rendered pseudocode ([HLIL traversal](https://api.binary.ninja/binaryninja.highlevelil-module.html#binaryninja.highlevelil.HighLevelILFunction.traverse)).

```python
# hlil_calls.py BINARY CALLEE_ADDRESS
import sys
import binaryninja as bn
from binaryninja import HighLevelILOperation as H

def candidate(insn, target):
    if insn.operation not in (H.HLIL_CALL, H.HLIL_TAILCALL):
        return None
    dest = insn.dest
    if dest.operation not in (H.HLIL_CONST_PTR, H.HLIL_IMPORT):
        return None
    if dest.constant == target and len(insn.params) > 2:
        if insn.params[2].operation != H.HLIL_CONST:
            return insn

target = int(sys.argv[2], 0)
with bn.load(sys.argv[1]) as bv:
    for func in bv.functions:
        hlil = func.hlil
        if hlil is None or hlil.root is None:
            print(f"unresolved HLIL: {func.start:#x}", file=sys.stderr)
            continue
        for call in hlil.traverse(candidate, target):
            print(f"{call.address:#x} {func.name}: {call.params[2]}")
```

Supply the function or import-slot address represented by `dest.constant` in this database, after verifying the prototype and size-argument index. This predicate tests a non-literal third argument only. Indirect destinations, thunks, intrinsic/inlined operations and alternate constant representations need separate handling; no hits do not mean no calls. Headless loading requires an eligible Binary Ninja license. Load [IL guidance](../../../offensive-tools/rev/binaryninja/references/il-guide.md) when the fact requires MLIL/SSA or value analysis.

## SQL over a live analysis database

Use SQL for joins over callers, imports, strings, types and xrefs. Inspect each engine's schema first: shared SQL syntax does not imply shared tables, columns or call-resolution semantics. Decompiler-backed virtual tables may compute rows on demand, so narrow functions/addresses before expensive joins.

```bash
# idasql: raw input is analyzed; saved IDBs retain manual analysis.
idasql -s target.i64 -q "SELECT name, size FROM funcs ORDER BY size DESC LIMIT 10"
idasql -s target.i64 -q "PRAGMA table_info(ctree_call_args)"

# ghidrasql: import once, then reopen the imported program explicitly.
ghidrasql --ghidra /path/to/ghidra --binary target.exe \
  --project ./proj --project-name demo -q "SELECT name, addr FROM funcs LIMIT 10"
ghidrasql --ghidra /path/to/ghidra --project ./proj --project-name demo \
  --program target.exe --no-analyze -q "SELECT name, addr FROM funcs LIMIT 10"

# bnsql uses -c for a one-shot query.
bnsql database.bndb -c "SELECT name, size FROM funcs ORDER BY size DESC LIMIT 10"
```

For IDA, `call_graph()`/`shortest_path()` can shortlist graph paths; unresolved indirect edges limit both positive and negative conclusions. A code xref count is not necessarily a call count. Check supported operations and flags in [idasql](https://github.com/allthingsida/idasql), [ghidrasql](https://github.com/0xeb/ghidrasql), or [bnsql](https://github.com/0xeb/bnsql). Keep mutation and embedded-Python features out of read-only query runs unless changing the analysis is the task.

## Calibrate before scaling

Load [patch and variant analysis](../../../knowledge-offensive/vuln-research/references/patch-and-variant-analysis.md) for semantic comparison and search-family decisions. For binary queries:

1. Locate the changed behavior in known-old and known-fixed artifacts. Inspect emitted operations on both sides; a source spelling may disappear during compilation.
2. Derive each constraint from that behavior: operand width, structural relationship, relevant function family, and protecting condition. A distinctive constant alone is an anchor, not a diagnosis.
3. Check that the known instance is found and a guarded look-alike is distinguished. Inspect mismatches before narrowing: they may expose missing extraction, inlining, a different fix, or an incorrect model.
4. Reserve additional builds/compiler settings as controls where available. Do not keep adding clauses solely to make the fixed sample return zero; retain justified broader candidates for manual review.
5. Before reporting a negative, establish that the relevant function/region was extracted and the query recognizes the positive control under comparable conditions. Otherwise report unresolved.

For example, the zlib [fix](https://github.com/madler/zlib/commit/5c44459c3b28a9bd3283aaceab7c615f8020c531) removed `overlay + s->lit_bufsize/sizeof(ush)`, where `overlay` was an `ushf *`. Division followed by pointer-element scaling can yield a low-bit-clearing mask in a byte-addressed expression. The [BinQL case study](https://blog.thalium.re/posts/binql-a-codeql-extension-for-binary-formats/) observed that compiled pattern; it is not a universal signature across compilers or builds. Confirm its operand relationship and surrounding buffer-layout change rather than testing only for `0xfffffffe`.

For patch presence, report **matches old behavior**, **matches correction**, or **unresolved/mixed** per artifact. Confirm the condition protects the operation on the relevant paths. An alternative fix or backport may have a different shape; a structural match alone establishes neither reachability nor impact.

### Type-layout shortlist

Query recovered types when investigating which layouts could explain an observed access. This example selects pointer fields fully within a byte window for a verified 64-bit target; the size range is a search constraint, not proof of allocator placement.

```ql
import binary
from StructureType st, Field f
where f.getDeclaratingType() = st
  and f.getType() instanceof PointerType
  and st.getSize() > 96.0 and st.getSize() <= 128.0
  and f.getOffset() >= 0x20 and f.getOffset() + 8 <= 0x38
select st.getName() as type_name, st.getSize() as size,
  f.getName() as field_name, f.getOffset() as offset
```

The API spelling `getDeclaratingType()` is intentional; sizes are `float`, field offsets are `int` in this [BinQL type model](https://github.com/thalium/BinQL/blob/76e78ad9f44f10f767795ec4d39cae94134d5b6c/qlpack/1.0.0/thalium/type.qll). Missing recovered types, typedef-wrapped pointers and inaccurate layouts can hide candidates. For lifetime investigations, separately establish allocation site, allocator/cache configuration, object lifetime and reachable access; a same-sized type or a direct-call path establishes none of these. Follow [heap methodology](../../../offensive-coding/heap-exploitation-dev/SKILL.md) only when that is the next scoped question.

### Own-build assurance

Compare release/debug or before/after artifacts built from recorded source revisions and settings. Query imported calls against an expected API set to investigate unexpected dependency paths; static presence does not establish runtime use. Review duplicated parsers or validation logic for inconsistent checks, and compare version/configuration literals against the release manifest. Validate differences against symbols, build inputs and traces before changing source or build configuration.

## Retain evidence and limits

- Save result addresses with artifact identity and image base; addresses from different builds are not interchangeable. Preserve query text and analysis databases for review.
- Record missing functions/types, decompilation warnings/timeouts, unresolved calls, inlining and excluded modules alongside hits. Empty results apply only to the analyzed representation and coverage.
- A direct-call graph is incomplete where function pointers, vtables or dispatch tables intervene. Local expression matching does not prove a value's origin or a guard's dominance.
- BinQL currently lacks the data-flow/taint libraries described as future work upstream. Use Ghidra p-code, Binary Ninja MLIL/SSA, or manual tracing when the question requires those facts.
- If building another extractor, preserve addresses, operand widths, node relationships and extraction failures. Parsing display text with tree-sitter requires a grammar for the actual decompiler output; text parsing does not recreate lost type or data-flow facts.
