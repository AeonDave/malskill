# .NET Reverse Engineering Supplement

Load this after `triage.md` when the sample is a managed PE. This reference goes deeper on assembly-specific workflow, deobfuscation order, config extraction, and mixed managed/native pivots. For runtime families outside plain .NET, see `languages.md`.

## Managed-first workflow

```text
managed triage -> obfuscator detection -> entry/config/resource path -> runtime decrypt pivot -> native interop pivot (if present)
```

The main decision is whether the assembly is mostly readable after deobfuscation or merely a thin launcher for another stage.

## High-value triage questions

1. **What obfuscator family?** ConfuserEx, SmartAssembly, .NET Reactor, Babel, or custom.
2. **Is config static, resource-backed, or runtime-only?**
3. **Does it load more assemblies?** `Assembly.Load`, `Assembly.LoadFrom`, reflection, resource streams.
4. **Is there native interop?** `DllImport`, delegates, shellcode loaders, RunPE.

## Practical deobfuscation order

### 1. Stabilize the assembly

- detect obfuscator first
- save a cleaned copy before deep annotation
- if the module decrypts at load time, let the constructor complete and save the in-memory state

```bash
de4dot --detect sample.exe
de4dot sample.exe -o sample_clean.exe
```

### 2. Find the real execution path

Do not assume `Main` contains the real logic. Common alternatives:

- module `.cctor`
- form/application startup handlers
- installer/custom action classes
- resource loader feeding `Assembly.Load()`
- command dispatcher inside a `Client`, `Settings`, or `Plugin` namespace

### 3. Break on the decrypt boundary, not every encrypted string

Best dynamic pivots:

- return of the main decrypt method
- config object construction
- `GetManifestResourceStream` consumer
- `Assembly.Load(byte[])`
- `Process.Start`, `RunPE`, or injection bridge method

This usually gives you the whole plaintext set at once instead of one string at a time.

## Instrument at the JIT boundary

The JIT's exported `getJit()` returns an `ICorJitCompiler*` whose first virtual method (vtable slot 0) is `CorJitResult compileMethod(ICorJitInfo* comp, CORINFO_METHOD_INFO* info, unsigned flags, BYTE** nativeEntry, ULONG* nativeSizeOfCode)`. A hook on that slot receives every method's IL before compilation (`CORINFO_METHOD_INFO` carries `ILCode`, `ILCodeSize`, `maxStack` and `EHcount`; `corinfo.h`), so a packed assembly can be logged, dumped or rewritten without patching the file on disk. Only compilations after the hook arrive: methods already JIT-compiled stay unseen until tiered compilation resubmits them for tier 1 (`CORJIT_FLAG_TIER0` → `CORJIT_FLAG_TIER1`), so relaunch the sample under the hook. One F# hook on this slot logged the method calls of a packed payload.

To prepend a call, build a same-signature `DynamicMethod`, then rewrite the body passed to the original `compileMethod`:

- Trampoline MSIL: `ldarg.0`–`ldarg.3` (`ldarg.s N` beyond) load the arguments, `ldc.i8` (`0x21`) pushes the trampoline's native entry pointer, `calli` (`0x29`) with a stand-alone signature token (ECMA-335 III.3.20) invokes it, `pop` when the signature returns a value, then the original IL follows.
- Raise `maxStack` to cover the trampoline's peak depth (arguments plus the pushed pointer); a tiny header has no `MaxStack` field and caps the stack at 8 entries, so a deeper trampoline forces a fat header.
- Shift every exception-handling clause by the trampoline length: `TryOffset`, `HandlerOffset` and a filter clause's `FilterOffset` grow, lengths stay. Layouts (ECMA-335 II.25.4.6, `corhdr.h`): small clauses are 12 bytes (2-byte flags, 2-byte try offset, 1-byte try length, 2-byte handler offset, 1-byte handler length, 4-byte token or filter), fat clauses 24 bytes with 4-byte fields; both start 4 bytes into the section (`kind & 0x3F == 1`, fat when `kind & 0x40`). The small form holds only offsets below 65536 and lengths below 256, and one overflowing clause converts the whole table. The JIT-side view is `CORINFO_EH_CLAUSE` with `CORINFO_EH_CLAUSE_FLAGS` (`corinfo.h`): 32-bit fields, no small/fat split.

## Resource and config extraction checklist

- `Properties.Resources`
- `.rsrc` entries with blobs or nested assemblies
- `Settings` / `Config` / `Gate` / `Panel` classes
- JSON/XML blobs decoded from Base64
- hardcoded mutex, install path, campaign ID, wallet list, extension filters

If static strings are sparse, assume the config lives in resources or is assembled at runtime.

## Mixed managed/native pivot

Pivot out of dnSpy when you see:

- `[DllImport]` or `Marshal.GetDelegateForFunctionPointer`
- manual mapping / RunPE helpers
- shellcode blobs copied into RWX memory
- native DLL dropped or reflectively loaded

At that point, continue with `pe-rev.md` for the native stage instead of forcing everything through the managed view.

## Family-oriented heuristics

### Stealers

- `Passwords`, `Wallets`, `Browsers`, `Clipper`, `Grabber`
- browser path tables and wallet extension lists
- webhook, Telegram, panel, or POST config blobs

### RATs

- `Settings` or `Client` with host/port/mutex
- plugin or command dispatch namespaces
- persistence plus surveillance capabilities in one assembly

### Loaders / droppers

- resource extraction followed by `Assembly.Load(byte[])`
- download + execute chains
- delay/sleep + anti-analysis + process injection bridge

## Common pitfalls

- **Over-trusting renamed symbols**: the namespace tree lies; control flow and object lifetimes do not.
- **Saving too late**: let the module decrypt, then save before making edits.
- **Missing resource-only payloads**: not all stage-2 assemblies touch disk.
- **Staying in dnSpy too long**: once native interop dominates, switch to native workflow.
- **Debugging on a live network**: many stealers exfiltrate immediately on first execution.

---

## Quick operator flow

**Goal**: Understand C#/VB.NET logic, bypass obfuscation, extract configs.

1. Detect obfuscator: `de4dot --detect sample.exe`
2. Deobfuscate: `de4dot sample.exe -o clean.exe`
3. Analyze in dnSpyEx — start at Entry Point (Ctrl+Shift+K); set breakpoints on decryption/config load
4. Watch for multi-stage loaders: `Assembly.Load()` + `GetManifestResourceStream` call sites
5. Network isolation is mandatory before dynamic debugging stealers/RATs

**Key tools:** dnSpyEx (decompiler/debugger/patcher), `de4dot` (deobfuscation), `ghidra` (fallback).
