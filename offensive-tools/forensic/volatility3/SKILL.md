---
name: volatility3
description: "Volatility3 memory forensics; process, module, network, registry, file, and suspicious-artifact triage from RAM images."
license: VSL-1.0
compatibility: "Volatility 3 2.28.2: Python 3.8+; Linux/macOS/Windows."
metadata:
  author: AeonDave
  version: "2.2"
---

# Volatility 3

Memory forensics — extract processes, network state, credentials, files, and malware artifacts from RAM images.

## Installation and symbols

```bash
python3 -m pip install volatility3
vol --help
```

The examples use `python3 vol.py` from the root of a [source checkout](https://github.com/volatilityfoundation/volatility3) installed with `python3 -m pip install -e .`. For a package install, replace that prefix with `vol`. Check the local plugin list before translating older commands.

Windows can fetch missing PDBs online. For offline work, keep the [symbol pack](https://github.com/volatilityfoundation/volatility3/tree/v2.28.2#symbol-tables) as `symbols/windows.zip` and test the actual image with `vol --offline -s ./symbols -f memory.raw windows.info`. An entry in `isfinfo` alone does not establish a match. For manual conversion or Linux banners, load [symbol troubleshooting](references/windows-memory-triage-flow.md#symbol-table-troubleshooting).

---

## Base Syntax

```bash
python3 vol.py -f <memory_image> <plugin>
python3 vol.py -f memory.raw windows.pslist   # Windows plugin
python3 vol.py -f memory.raw linux.pslist     # Linux plugin
```

Output to file:
```bash
python3 vol.py -f memory.raw windows.pslist > pslist.txt 2>/dev/null
```

---

## Windows Plugins — Full Reference

### Process Analysis

```bash
# List processes (flat, fast)
python3 vol.py -f memory.raw windows.pslist

# Process tree (shows parent/child relationships)
python3 vol.py -f memory.raw windows.pstree

# Pool scan can also return terminated processes
python3 vol.py -f memory.raw windows.psscan

# Detailed process info (PID, PPID, handles, threads, path)
python3 vol.py -f memory.raw windows.cmdline     # command line of each process
python3 vol.py -f memory.raw windows.dlllist     # DLLs loaded per process
python3 vol.py -f memory.raw windows.handles     # open handles (files, registry, mutexes)

# Filter by PID
python3 vol.py -f memory.raw windows.dlllist --pid 1234
python3 vol.py -f memory.raw windows.handles --pid 1234
```

**Key fields in pslist:**
- `PID` / `PPID` — process and parent ID
- `ImageFileName` — process name (max 15 chars — truncated!)
- `CreateTime` — when process started
- `Offset(V)` — virtual memory address

Compare `pslist` and `psscan` by process object offset in the same address space, PID and creation time. A scan-only record is a lead, not proof of hiding: inspect `ExitTime`, PID reuse and acquisition gaps. See the [batch comparison](references/windows-memory-triage-flow.md#batch-triage-script).

**Suspicious indicators:**
- `svchost.exe` with no parent `services.exe`
- `explorer.exe` with parent other than `userinit.exe`
- Unexpected process counts for the session and boot phase; multiple `csrss.exe` instances across sessions are normal.
- Process name with extra space or unicode lookalike

### Network Analysis

```bash
# Active and recently closed connections
python3 vol.py -f memory.raw windows.netstat

# All network artifacts (broader)
python3 vol.py -f memory.raw windows.netscan

# Sort the default tab-separated rows by PID, not ForeignAddr
python3 vol.py -f memory.raw windows.netscan | sort -t $'\t' -k8,8n
```

**Fields:** Offset, Proto, LocalAddr, LocalPort, ForeignAddr, ForeignPort, State, PID, Owner, Created

### Memory Region Analysis

```bash
# Virtual address descriptors (mapped memory regions per process)
python3 vol.py -f memory.raw windows.vadinfo --pid 1234

# Find VAD regions with executable + write (RWX) — injection indicator
python3 vol.py -f memory.raw windows.vadinfo 2>/dev/null | grep -E "RWX|PAGE_EXECUTE_READWRITE"

# Memory map for a process
python3 vol.py -f memory.raw windows.memmap --pid 1234

# Dump all memory pages of a process
python3 vol.py -f memory.raw windows.memmap --pid 1234 --dump
```

### Code Injection Detection

```bash
# Scan for injected code / process hollowing
python3 vol.py -f memory.raw windows.malfind

# Malfind with dump (extract suspicious regions)
python3 vol.py -f memory.raw windows.malfind --dump --pid 1234

# Output: PID, process name, start address, VAD flags, MZ header bytes
# MZ header in rwx region = classic injected PE
```

**Malfind output pattern — injection:**
```
4608    explorer.exe    0x400000  PAGE_EXECUTE_READWRITE  MZ....
```

### DLL and Module Analysis

```bash
# Loaded DLLs per process
python3 vol.py -f memory.raw windows.dlllist

# Hidden/unlinked DLLs (rootkit indicator)
python3 vol.py -f memory.raw windows.ldrmodules

# Compare ldrmodules vs dlllist — discrepancies = hidden DLL
python3 vol.py -f memory.raw windows.ldrmodules 2>/dev/null | grep "False"

# Kernel modules (drivers)
python3 vol.py -f memory.raw windows.modules
python3 vol.py -f memory.raw windows.modscan   # includes unlinked
```

### Credential Extraction

**v2.28+**: `windows.hashdump`, `windows.cachedump`, and `windows.lsadump` were removed. Use registry hive dump + secretsdump instead.

```bash
# Dump all registry hives from memory to a directory
mkdir hives
python3 vol.py -f memory.raw -o hives windows.registry.hivelist --dump
# Output: hives/registry.SAM.<addr>.hive, registry.SYSTEM.<addr>.hive, registry.SECURITY.<addr>.hive, etc.

# Offline credential extraction (impacket — shell glob expands to actual filename)
secretsdump.py \
  -sam hives/registry.SAM.*.hive \
  -system hives/registry.SYSTEM.*.hive \
  -security hives/registry.SECURITY.*.hive \
  LOCAL
# Output: Administrator:500:aad3b435...:NTHASH:::  LSA secrets, cached domain hashes

# Legacy (Volatility < 2.28 only — will error on 2.28+):
python3 vol.py -f memory.raw windows.hashdump
python3 vol.py -f memory.raw windows.cachedump
python3 vol.py -f memory.raw windows.lsadump
```

### Registry

```bash
# List registry hives in memory
python3 vol.py -f memory.raw windows.registry.hivelist

# Print registry key value
python3 vol.py -f memory.raw windows.registry.printkey --key "SOFTWARE\Microsoft\Windows\CurrentVersion\Run"

# Dump full hive (offline parsing with regedit/regripper)
python3 vol.py -f memory.raw windows.registry.hivelist --dump
```

### File Extraction

```bash
# Scan for file objects in memory
python3 vol.py -f memory.raw windows.filescan

# Find specific file
python3 vol.py -f memory.raw windows.filescan 2>/dev/null | grep -i ".exe"
python3 vol.py -f memory.raw windows.filescan 2>/dev/null | grep -i "flag"

# Dump file by virtual address (from filescan output)
python3 vol.py -f memory.raw windows.dumpfiles --virtaddr 0xXXXXXXXXXXXX

# Dump all files (slow on large dumps)
python3 vol.py -f memory.raw windows.dumpfiles
```

### Process and Memory Dump

```bash
# Dump full process memory
python3 vol.py -f memory.raw windows.memmap --pid 1234 --dump

# Dump process executable (<pid>.<name>.<imagebase>.dmp)
python3 vol.py -f memory.raw windows.pslist --pid 1234 --dump

# Dump mapped DLLs from the process
python3 vol.py -f memory.raw windows.dlllist --pid 1234 --dump

# Search the memmap dump, not the reconstructed executable
strings -n 8 pid.1234.dmp | grep -i flag
```

### User and Session

```bash
# Logged-on users / session info
python3 vol.py -f memory.raw windows.sessions
python3 vol.py -f memory.raw windows.getservicesids

# Environment variables per process
python3 vol.py -f memory.raw windows.envars --pid 1234
```

### Other Useful Plugins

```bash
# Scheduled tasks
python3 vol.py -f memory.raw windows.scheduled_tasks

# Services (name, state, binary path)
python3 vol.py -f memory.raw windows.svcscan

# Mutexes (malware often creates unique mutex)
python3 vol.py -f memory.raw windows.handles --pid 1234 2>/dev/null | grep Mutant

# Inspect kernel system call table entries, not per-process hooks
python3 vol.py -f memory.raw windows.ssdt
```

---

## Linux Plugins

```bash
# Supplied custom ISF: -s takes the directory containing the JSON, not the JSON path
python3 vol.py -s /path/to/symbols -f memory.raw linux.pslist.PsList

# Processes and runtime context
python3 vol.py -f memory.raw linux.pslist.PsList
python3 vol.py -f memory.raw linux.pstree.PsTree
python3 vol.py -f memory.raw linux.psscan.PsScan
python3 vol.py -f memory.raw linux.psaux.PsAux
python3 vol.py -f memory.raw linux.envars.Envars

# Network and files
python3 vol.py -f memory.raw linux.sockstat.Sockstat
python3 vol.py -f memory.raw linux.sockscan.Sockscan
python3 vol.py -f memory.raw linux.lsof.Lsof
python3 vol.py -f memory.raw linux.proc.Maps
python3 vol.py -f memory.raw linux.pagecache.Files

# Kernel state and rootkit pivots
python3 vol.py -f memory.raw linux.lsmod.Lsmod
python3 vol.py -f memory.raw linux.malware.hidden_modules.Hidden_modules
python3 vol.py -f memory.raw linux.malware.modxview.Modxview
python3 vol.py -f memory.raw linux.malware.check_modules.Check_modules
python3 vol.py -f memory.raw linux.kmsg.Kmsg
python3 vol.py -f memory.raw linux.tracing.tracepoints.CheckTracepoints
python3 vol.py -f memory.raw linux.tracing.ftrace.CheckFtrace
```

Load [references/linux-rootkit-triage.md](references/linux-rootkit-triage.md) when a Linux dump shows hidden modules or processes, incomplete network listings, kernel taints, tracepoint/ftrace hooks, or a supplied custom ISF.

---

## Investigation Workflows

### Workflow 1: Full Windows triage

```bash
MEM="memory.raw"
vol() { python3 vol.py -f "$MEM" "$@" 2>/dev/null; }

# Phase 1 — baseline
vol windows.pslist > pslist.txt
vol windows.psscan > psscan.txt
vol windows.pstree
vol windows.netscan > netscan.txt
vol windows.cmdline > cmdline.txt

# Phase 2 — anomaly hunt
# Compare only successful, nonempty reports as above; column 2 is PPID, not PID.
grep -E "443|8080|4444|1337" netscan.txt        # suspicious ports
grep -E "Temp|AppData|ProgramData" cmdline.txt  # suspicious paths

# Phase 3 — injection check
vol windows.malfind > malfind.txt
grep -E "MZ|PAGE_EXECUTE_READWRITE" malfind.txt

# Phase 4 — credentials (v2.28+: hivelist dump + secretsdump; see Credential Extraction section)
mkdir -p hives; vol -o hives windows.registry.hivelist --dump
secretsdump.py -sam hives/registry.SAM.*.hive -system hives/registry.SYSTEM.*.hive -security hives/registry.SECURITY.*.hive LOCAL

# Phase 5 — artifacts
vol windows.filescan > filescan.txt
grep -iE "flag|secret|password|\.txt|\.docx" filescan.txt
```

### Workflow 2: Find and extract suspicious process

```bash
# 1. Identify suspicious PID
python3 vol.py -f memory.raw windows.psscan 2>/dev/null | grep -i "cmd\|powershell\|wscript"

# 2. Get command line
python3 vol.py -f memory.raw windows.cmdline --pid 1234

# 3. Check injected memory
python3 vol.py -f memory.raw windows.malfind --pid 1234

# 4. Dump process binary
python3 vol.py -f memory.raw windows.pslist --pid 1234 --dump

# 5. Check strings in dumped binary
strings -n 8 1234.*.dmp | grep -iE "flag|key|pass|http|C2"
```

### Workflow 3: File extraction from memory

```bash
# Find files of interest
python3 vol.py -f memory.raw windows.filescan 2>/dev/null | grep -iE "flag|\.txt|\.zip|interesting"

# Get virtual address from output (3rd column)
# Example: 0xce89890 .\Users\user\Desktop\flag.txt

# Dump it
python3 vol.py -f memory.raw windows.dumpfiles --virtaddr 0xce89890

# If dump produces .dat file, check type
file file.0xce89890.dat
strings file.0xce89890.dat
```

### Workflow 4: Linux credential recovery

```bash
# Bash history from memory
python3 vol.py -f memory.raw linux.bash.Bash 2>/dev/null

# Find interesting env vars
python3 vol.py -f memory.raw linux.envars.Envars 2>/dev/null | grep -iE "pass|key|flag|secret|token"

# Find and recover cached /etc/shadow pages
python3 vol.py -f memory.raw linux.pagecache.Files --find /etc/shadow
python3 vol.py -f memory.raw linux.pagecache.InodePages --find /etc/shadow --dump
```

---

## Quick Reference — Common Incident Patterns

| Goal | Command |
|------|---------|
| Triage scan-only processes | Compare `windows.psscan` with `windows.pslist`, then check exit and creation times |
| Find C2 connections | `windows.netscan` → look for unusual foreign IPs/ports |
| Find injected shellcode | `windows.malfind` → MZ header in RWX VAD |
| Recover deleted file | `windows.filescan` → `windows.dumpfiles --virtaddr` |
| Dump credentials | v2.28+: `windows.registry.hivelist --dump` → `secretsdump.py LOCAL`; legacy: `windows.hashdump`/`cachedump`/`lsadump` |
| Find target string in memory | `windows.filescan` grep indicator, then `dumpfiles` |
| Bash history | `linux.bash.Bash` |
| Suspicious env var | `linux.envars.Envars` plus parent/child comparison |
| Network connections | `linux.sockstat.Sockstat` / `windows.netscan` |
| Process command line | `windows.cmdline` |

## Resources

| File | When to load |
|------|--------------|
| [references/windows-memory-triage-flow.md](references/windows-memory-triage-flow.md) | Windows symbol troubleshooting, Vol2-to-Vol3 translation, injection, MFT, and registry workflows. |
| [references/linux-rootkit-triage.md](references/linux-rootkit-triage.md) | Custom Linux ISFs, hidden modules, kernel hook attribution, load provenance, C2/process correlation, and environment pivots. |
