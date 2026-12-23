# Volatility3 — Deep Reference

## Vol2 → Vol3 Command Translation

| Vol2 | Vol3 |
|------|------|
| `imageinfo` | `windows.info` |
| `pslist -p PID` | `windows.pslist --pid PID` |
| `dlllist -p PID` | `windows.dlllist --pid PID` |
| `cmdscan` | `windows.cmdscan` (console history); `windows.cmdline` shows process arguments |
| `netscan` | `windows.netscan` |
| `connscan` | No direct equivalent; `windows.netscan` scans network objects on supported Windows versions |
| `malfind -p PID` | `windows.malfind --pid PID` |
| `dumpfiles -Q ADDR` | `windows.dumpfiles --physaddr ADDR` for a physical file object address; `--virtaddr` takes a virtual address |
| `procdump -p PID` | `windows.pslist --pid PID --dump` |
| `memdump -p PID` | `windows.memmap --pid PID --dump` |
| `hivelist` | `windows.registry.hivelist` |
| `printkey -K "path"` | `windows.registry.printkey --key "path"` |
| `mftparser` | `windows.mftscan.MFTScan` |
| `shimcache` | `windows.shimcachemem` |
| `svcscan` | `windows.svcscan` |
| `modules` | `windows.modules` |
| `modscan` | `windows.modscan` |
| `ldrmodules -p PID` | `windows.ldrmodules --pid PID` |
| `hashdump` | `windows.hashdump` |
| `cachedump` | `windows.cachedump` |
| `lsadump` | `windows.lsadump` |
| `ssdt` | `windows.ssdt` |

The stock 2.28.2 plugin list has no entry for `atoms`, `atomscan` or `clipboard`.

---

## Symbol Table Troubleshooting

Volatility matches the Windows PDB **filename, GUID and age** in the [ISF metadata](https://volatility3.readthedocs.io/en/stable/symbol-tables.html). Use the exact PDB from the captured build. `pdbconv` ships with Volatility 3; pass the full filename including `.pdb` to `-p`, even for a local file, to set the database name explicitly.

```bash
mkdir -p symbols/windows
python3 -m volatility3.framework.symbols.windows.pdbconv -f ntkrnlmp.pdb -p ntkrnlmp.pdb -o symbols/windows/ntkrnlmp.json
# Alternatively, set GUID_AGE to the symbol server key from the kernel's RSDS record:
# python3 -m volatility3.framework.symbols.windows.pdbconv -p ntkrnlmp.pdb -g "$GUID_AGE" -o symbols/windows/ntkrnlmp.json
vol --offline -s ./symbols isfinfo --filter ntkrnlmp
vol --offline -s ./symbols -f memory.raw windows.info
```

`isfinfo --filter` matches file URIs. If the file is listed but the kernel is unresolved, compare `metadata.windows.pdb` against the image, not the JSON filename.

---

## Linux Memory Analysis

Match the image's entire kernel banner, including the build timestamp. `uname -r` describes the analyst's host. Use [dwarf2json](https://github.com/volatilityfoundation/dwarf2json) with the matching debug kernel.

```bash
vol -f linux.mem banners
mkdir -p symbols/linux
dwarf2json linux --elf /path/to/matching/vmlinux > symbols/linux/linux-kernel.json
vol -s ./symbols -f linux.mem linux.pslist
# The examples below assume the ISF is in the default symbol tree; otherwise add -s ./symbols before -f.

# Core Linux plugins
python3 vol.py -f linux.mem linux.pslist
python3 vol.py -f linux.mem linux.pstree
python3 vol.py -f linux.mem linux.bash             # bash history from memory
python3 vol.py -f linux.mem linux.sockstat          # sockets and connections
python3 vol.py -f linux.mem linux.lsmod            # loaded kernel modules
python3 vol.py -f linux.mem linux.check_modules    # find hidden/rogue modules
python3 vol.py -f linux.mem linux.malfind
python3 vol.py -f linux.mem linux.envars           # env vars per process
python3 vol.py -f linux.mem linux.proc.Maps        # memory maps per process
python3 vol.py -f linux.mem linux.keyboard_notifiers  # notifier-chain keyloggers only (walks keyboard_notifier_list); an IRQ-sharing tap registers no notifier: correlate with linux.check_modules and, on a live host, the IRQ 1 handler names in /proc/interrupts
python3 vol.py -f linux.mem linux.pagecache.Files --find /etc/shadow   # page-cache lookup by full path
python3 vol.py -f linux.mem linux.pagecache.Files --find /tmp/backdoor
```

---

## Advanced Injection Detection

### Process Hollowing

```bash
# Cross-check: VAD base address differs from known PE base
python3 vol.py -f memory.raw windows.vadinfo --pid 1234 | grep "EXECUTE"

# Dump suspicious region
python3 vol.py -f memory.raw windows.malfind --pid 1234 --dump
strings pid.1234.*.dmp | grep -iE "flag|cmd|powershell|http"
```

### Hidden DLLs (Reflective Injection)

```bash
# ldrmodules: False False False = DLL not in PEB loader list
python3 vol.py -f memory.raw windows.ldrmodules 2>/dev/null | grep "False.*False.*False"

# Dump hidden DLL address
python3 vol.py -f memory.raw windows.dumpfiles --virtaddr 0xXXXXXXXX
file module.0xXXX.dat    # identify type
```

### Kernel Rootkit: SSDT Hooks

```bash
# Hooked SSDT entries = non-ntoskrnl function pointers
python3 vol.py -f memory.raw windows.ssdt 2>/dev/null | grep -v "ntoskrnl\|win32k"
```

---

## MFT Scan (NTFS artifacts from memory)

```bash
# Find files via $MFT cached in memory (includes deleted)
python3 vol.py -f memory.raw windows.mftscan.MFTScan > mft.txt
grep -iE "flag|secret|password" mft.txt

# Alternate Data Streams via MFT
python3 vol.py -f memory.raw windows.mftscan.ADS
```

---

## Shimcache / Execution Evidence

[AppCompatCache](https://cloud.google.com/blog/topics/threat-intelligence/caching-out-the-val/) can contain entries for binaries that never ran. Preserve path, OS build and timestamp type. A file modification timestamp is not a launch time; compare with process creation records before inferring execution.

```bash
# Preserve unfiltered output and plugin errors before narrowing the paths.
python3 vol.py -f memory.raw windows.shimcachemem > shimcache.txt 2> shimcache.err &&
grep -iE "temp|appdata|programdata|users" shimcache.txt
```

---

## Memory Image Format Reference

| Format | Extension | Source |
|--------|-----------|--------|
| Raw dump | `.raw` `.mem` `.bin` | winpmem, avml, LiME |
| Windows crash dump | `.dmp` | WinDbg, Windows kernel |
| Hibernation | `hiberfil.sys` | Windows auto |
| VMware snapshot or suspended VM | `.vmem` with matching `.vmsn` or `.vmss` | Keep files from the same capture together |
| VirtualBox | `.elf` | vboxmanage debugvm |
| LiME (Linux) | `.lime` | LiME kernel module |

For a VMware pair, open the memory file with `vol -f vm.vmem windows.info`. The [VMware stacker](https://volatility3.readthedocs.io/en/stable/_modules/volatility3/framework/layers/vmware.html) looks for same-stem metadata beside it, trying `.vmss` before `.vmsn`. Do not mix generations or pass the metadata as a second primary image. Verify the resulting layers and OS details before process triage.

For hibernation files, check format and build support in the installed reader. A filename is not evidence that the file is a supported raw memory image. Preserve the source and document the converter, output hash and missing ranges if conversion is needed.

---

## Batch Triage Script

```bash
#!/bin/bash
# Usage: ./vol_triage.sh memory.raw
MEM=${1:?Provide a memory image}; OUT="vol_out"; mkdir -p "$OUT" || exit 1

for plugin in windows.pslist windows.psscan windows.pstree windows.cmdline \
              windows.netscan windows.malfind windows.filescan windows.svcscan \
              windows.hashdump windows.ldrmodules windows.registry.hivelist; do
  echo "[*] $plugin"
  report="$OUT/${plugin//./_}.txt"
  if ! python3 vol.py -f "$MEM" "$plugin" > "$report" 2> "$report.err"; then
    echo "Incomplete: $plugin (see $report.err)" >&2
    mv -f "$report" "$report.partial" || exit 1
    : > "$report" || exit 1
  fi
done

# Anomaly summary
echo "=== Scan-only process candidates (check ExitTime and PID reuse) ===" > "$OUT/anomalies.txt"
# Default quick renderer: PID, PPID, ImageFileName, Offset(V), ..., CreateTime, ExitTime.
# Reject empty output and incompatible column layouts.
awk -F '\t' '
  $1 == "PID" && $4 == "Offset(V)" && $9 == "CreateTime" { header[FILENAME]=1; next }
  header[FILENAME] && $1 ~ /^[0-9]+$/ && $4 ~ /^0x/ {
    key = $4 SUBSEP $1 SUBSEP $9
    if (FILENAME == ARGV[1]) { listed[key]=1; n++ }
    else if (n && !(key in listed)) print
    rows[FILENAME]++
  }
  END { if (!n || !rows[ARGV[2]]) print "Comparison unavailable: check plugin errors and renderer columns" }
' "$OUT/windows_pslist.txt" "$OUT/windows_psscan.txt" >> "$OUT/anomalies.txt"
echo "=== Suspicious cmdline ===" >> $OUT/anomalies.txt
grep -iE "bypass|encoded|downloadstring|temp|appdata" $OUT/windows_cmdline.txt >> $OUT/anomalies.txt
echo "=== Hidden DLLs ===" >> $OUT/anomalies.txt
grep "False.*False.*False" $OUT/windows_ldrmodules.txt >> $OUT/anomalies.txt
echo "[*] Anomaly summary: $OUT/anomalies.txt"
```
