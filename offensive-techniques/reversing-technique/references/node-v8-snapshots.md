# Node.js / V8 Startup Snapshot Reversing

Load after `triage.md` when a `pkg`, `nexe`, or SEA executable embeds JavaScript or a V8 snapshot.

---

## Category 1: Recognition

### 1.1 Quick identification

```bash
strings binary | grep -iE "snapshot_blob|v8\.getHeap|SEA_FUSE|pkg/prelude|nexe"
strings binary | grep -E "NODE_SEA_FUSE_fce680ab2cc467b6e072b8b5df1996b2"
```

**Packaging clues, not unique identifiers:**

| Bundler | What the evidence supports |
|---|---|
| [`pkg`](https://github.com/vercel/pkg#snapshot-filesystem) | Snapshot paths and the runtime prelude support a packaged filesystem. A `/snapshot/` path alone is ambiguous: nexe can emit the same prefix. |
| [Node.js SEA](https://nodejs.org/api/single-executable-applications.html) | The stock runtime can contain the fuse ending in `:0`. The builder flips it to `:1` for an injected resource. A match on the name alone does not establish an application or a V8 snapshot. |
| [`nexe`](https://github.com/nexe/nexe/blob/master/src/compiler.ts) | The footer marker is `<nexe~~sentinel>`. An occurrence in the runtime's own code is not by itself a footer. |

A `snapshot_blob.bin` string does not identify a serialization layout. Record the producer version: for example, [Node 26.3.0’s V8 `SnapshotData`](https://github.com/nodejs/node/blob/v26.3.0/deps/v8/src/snapshot/snapshot-data.h) has 32-bit magic and payload-length fields, not a universal ASCII signature or a header for the entire SEA resource. Failure to load with an unrelated runtime does not establish corruption.

### 1.2 Binary structure (pkg)

A `pkg`-produced binary is:
```
[Node.js runtime binary] + [PAYLOAD SECTION] + [MANIFEST]
```

The payload section contains:
- A virtual filesystem (VFS) of JS source files or snapshot
- The entry point path

```bash
# Locate the payload: entrypoint and VFS paths are plain strings near the end of the file
strings -o binary | grep -E 'pkg/prelude|/snapshot/' | tail -5
# Dump the VFS with pkg-unpacker (see §2.1)
```

### 1.3 Binary structure (Node.js SEA, v20+)

SEA does NOT append the blob after the fuse. `postject` writes the blob to a
format-specific container and flips the fuse's trailing `:0` to `:1` so the
loader knows a resource is present:

- **PE**: resource named `NODE_SEA_BLOB` (parse with `pefile` / `Resource Hacker`).
- **Mach-O**: section `NODE_SEA_BLOB` inside segment `NODE_SEA` (`otool -s NODE_SEA NODE_SEA_BLOB`).
- **ELF**: note named `NODE_SEA_BLOB` (`readelf -n` / `objcopy --dump-section`).

```bash
strings binary | grep "NODE_SEA_FUSE"          # sentinel; ends in :1 when a blob was injected

# ELF example
objcopy --dump-section .note.NODE_SEA_BLOB=sea.blob ./binary

# PE example (Python)
python3 - << 'EOF'
import pefile
pe = pefile.PE('binary.exe')
for rt in pe.DIRECTORY_ENTRY_RESOURCE.entries:
    for name in rt.directory.entries:
        if str(name.name) == 'NODE_SEA_BLOB':
            for lang in name.directory.entries:
                d = lang.data.struct
                blob = pe.get_data(d.OffsetToData, d.Size)
                open('sea.blob','wb').write(blob)
EOF

# Mach-O example
otool -s NODE_SEA NODE_SEA_BLOB ./binary       # or use lief.MachO to dump section bytes
```

---

## Category 2: Extraction Workflow

### 2.1 pkg — extract VFS (JS files)

```bash
# pkg-unpacker (Bun; also handles nexe, caxa, Node SEA and Bun binaries) — not on npm
git clone https://github.com/LockBlock-dev/pkg-unpacker && cd pkg-unpacker && bun install
bun run start -- -i ./target_binary -o ./unpacked     # writes the VFS under its snapshot paths; JS comes out as V8 bytecode unless the binary was built with --no-bytecode

# pkg-fetch: matching Node.js runtime base for running extracted bytecode (vercel/pkg is deprecated; node18 is its last base)
npx pkg-fetch --node-range node18 --platform linux --arch x64

# Manual: search for JS source markers
strings binary | grep -E "^\s*(const|let|var|function|require|module\.exports)"

# If JS is in a V8 snapshot (not plain text), proceed to §2.2
```

### 2.2 V8 snapshot → JS recovery

When JS is compiled into a V8 startup snapshot, source is not directly present. Options:

**Option A — Run the binary and take the script where its own runtime hands it to V8 (best when the binary executes)**
The snapshot only loads inside the runtime that built it: a stock `node --snapshot-blob <file> <script>` reads `<file>` for node itself (an empty or foreign blob aborts on startup) and never runs the packaged binary. So run the target and capture at the loader (Option C), or attach a debugger to `node::LoadEnvironment`.

**Option B — Ghidra / radare2 static approach (partial)**
```bash
# Locate the snapshot blob in the binary
# Load as raw bytes, look for V8 context markers, string constants in the serialized heap
strings extracted_snapshot.bin | grep -E "function|require|exports"
```

**Option C — Frida dynamic extraction**
```javascript
// Hook v8::StartupData or the snapshot deserialization
// Intercept Node.js module loading
Interceptor.attach(Module.getGlobalExportByName('node::LoadEnvironment'), {   // Frida 17+
  onEnter(args) {
    // args[0] = env, args[1] = main script string
    const script = args[1].readUtf8String();
    if (script) send({ type: 'script', data: script });
  }
});
```

### 2.3 nexe extraction

```bash
# nexeDecompiler (Python; not on PyPI): unpacks the bundle into <binary>_decompiled (or --dest) and reports the entrypoint
pip install -U git+https://github.com/unex/nexeDecompiler.git
nexedecompiler --dest ./output ./target_binary

# nexeruncator (Go): extracts only the embedded script (writes <entrypoint>.js into the current directory)
go install github.com/blue-devil/nexeruncator@latest
nexeruncator extract --file ./target_binary

# Manual: the file ends with <nexe~~sentinel> followed by two little-endian doubles (launch-code size, resource size);
# before them the bundle, before that the launch code, at the start the Node binary
grep -a -b -o '<nexe~~sentinel>' binary | tail -1
```

---

## Category 3: JavaScript Analysis

Once JS source is recovered (plain text or partially), proceed:

### 3.1 Identify entry point

```bash
# pkg writes the entrypoint in the manifest
strings binary | grep -iE "require\(|\.\/index|\/app\.|main\.js"
# Look for the startup module path
```

### 3.2 Deobfuscation

Most `pkg`-bundled production code applies a JS obfuscator:

| Obfuscator | Indicator | Deobfuscation |
|---|---|---|
| `javascript-obfuscator` | `_0x` variable names, hex string arrays | `de4js.com`, `deobfuscate.io`, or `synchrony` |
| `UglifyJS` | Single-char variable names, no whitespace | prettier + rename pass |
| Custom eval packer | `eval(function(p,a,c,k,e,d){...})` | Run in isolated Node.js REPL + intercept eval |

**Synchrony (automated JS deobfuscation for `javascript-obfuscator` output):**
```bash
npm install -g deobfuscator     # npm package name; CLI binary is `synchrony`
synchrony obfuscated.js         # writes obfuscated.cleaned.js beside input
```

**eval interception:**
```javascript
// Run in Node.js with --inspect or via node-red
const origEval = eval;
eval = function(code) { require('fs').appendFileSync('/tmp/eval_log.js', code + '\n---\n'); return origEval(code); };
require('./obfuscated');
```

### 3.3 Locate key logic

```bash
# After deobfuscation, search for crypto, network, file ops
grep -E "crypto\.|https?\.|fs\.|child_process\.|require\(" clean.js | head -50
grep -iE "password|secret|key|token|credential|encrypt|decrypt" clean.js
```

### 3.4 Dynamic analysis

```bash
# Run with Node.js inspector
node --inspect-brk extracted.js
# Connect Chrome DevTools → chrome://inspect
# Set breakpoints on module.exports functions, crypto operations

# Or run directly and intercept at the process level
strace -e trace=network,file node extracted.js 2>&1 | head -100
```

---

## Category 4: Anti-Analysis in Bundled Executables

Some bundled executables detect analysis:
- Check `process.env.NODE_ENV` — some bundles activate debug/safe mode under known env vars
- Check `process.argv[0]` — expect the original binary name; launching as `node script.js` may bypass checks
- Integrity check on the VFS snapshot — modifying extracted JS and re-bundling may fail CRC validation

**Bypass:**
```bash
# Rename your analysis binary to match expected name
cp node custom_binary_name
./custom_binary_name extracted.js

# Or: use Frida to intercept the integrity check function
```

---

## Tool citations

- `ghidra` / `radare2` — locate snapshot blob, static string analysis
- `frida` — intercept module loading, script extraction at runtime
- `strings` — initial detection and string mining
- `pkg-unpacker` (Bun) / `nexeDecompiler` / `nexeruncator` — VFS and bundle extraction (see §2.1, §2.3); `pkg-fetch` (npm) — runtime base for extracted bytecode
- `synchrony` / `deobfuscate` — JS deobfuscation (external npm tools)
- `node --inspect-brk` — browser DevTools debugging of extracted JS
