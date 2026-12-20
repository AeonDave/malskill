# Linux Kernel-Rootkit Triage

Use this workflow when a Linux memory image shows hidden modules or processes, incomplete diagnostic output, suspicious sockets, kernel taints, or ftrace/tracepoint manipulation.

## Establish trustworthy symbols

1. Hash the memory image and supplied ISF; keep both immutable.
2. Match the complete image banner to the debug kernel as in [Linux symbol setup](windows-memory-triage-flow.md#linux-memory-analysis). Pass the symbol root to `-s` (e.g. `symbols/` for `symbols/linux/kernel.json`):

```bash
vol -q -s /path/to/symbols -f linux.mem linux.pslist.PsList
```

3. Compare `PsList` and `Lsmod` for plausibility. Both rely on the same symbols. An unsatisfied symbol requirement, a plugin exception and a successful query with no rows are different outcomes. Check missing pages, kernel features and plugin support before interpreting a negative result.
4. Save `vol -h` with stderr: it includes the framework version and available plugin names. Version 2.28.2 rejects `vol --version`.

## Collect once, filter later

Use a fresh output directory and retain stderr, stdout and the exit status for each plugin. Keep partial output separate from successful reports.

```bash
collect() {
    local name=$1 plugin=$2 rc=0
    vol -q -s "$SYMBOLS" -f "$MEM" "$plugin" > "$name.tsv" 2> "$name.stderr" || rc=$?
    printf '%s\t%s\n' "$plugin" "$rc" >> status.tsv
    if (( rc != 0 )); then mv -- "$name.tsv" "$name.partial"; fi
}
collect pslist linux.pslist.PsList
collect psaux linux.psaux.PsAux
collect envars linux.envars.Envars
collect sockstat linux.sockstat.Sockstat
collect kmsg linux.kmsg.Kmsg
collect lsmod linux.lsmod.Lsmod
collect hidden_modules linux.malware.hidden_modules.Hidden_modules
collect modxview linux.malware.modxview.Modxview
collect check_modules linux.malware.check_modules.Check_modules
collect tracepoints linux.tracing.tracepoints.CheckTracepoints
collect ftrace linux.tracing.ftrace.CheckFtrace
```

## Interpret module evidence

- Treat `Lsmod` as the linked-list baseline, not a complete inventory.
- A strong hidden-module candidate is `False,False,True` in `Modxview`: absent from procfs/sysfs but present in the memory scan. Corroborate it with `Hidden_modules` and code addresses attributed to the same module.
- Record taints exactly. Out-of-tree and unsigned taints explain provenance; they do not alone prove maliciousness.
- Search `Kmsg` for the module-load record. Its numeric timestamp is seconds since boot, and `Task(<pid>)` identifies the loader even when that process exited before acquisition.

## Attribute hooks correctly

- `CheckTracepoints` identifies the tracepoint, probe address, priority, and owning module.
- `CheckFtrace` maps each ftrace registration to its callback, hooked symbol set, module, and module base.
- Count module-attributed ftrace registrations when asked for installed hooks. Do not count unique callback addresses: one centralized callback can service many registrations.
- A row can name several aliased symbols. Deduplicate only when the question explicitly asks for unique functions rather than registrations.
- Prioritize filesystem/process hiding (`getdents*`), TCP sequence rendering (`tcp4_seq_show`/`tcp6_seq_show`), and packet receive paths (`icmp_rcv`, `tpacket_rcv`) as capability pivots, then confirm ownership by module address.

## Correlate sockets, processes, and environment

- `Sockstat` may show the same socket once per duplicated file descriptor. Deduplicate by `(NetNS, PID, Sock Offset)` before counting sessions.
- Correlate every unusual peer with `PsList`/`PsAux`: parent PID, UID, start time, command line, and process name distinguish a reverse shell from a legitimate service.
- Compare parent and child environments. A control variable present only in a spawned shell is a pivot to UID/EUID, lineage, and command history; it is not proof of privilege escalation by itself.
- Treat an endpoint as C2 only after the socket and process context agree; use PCAP or logs as an additional source when available.

## Quality gate

Report a rootkit finding only when at least two independent structures agree: module cross-view plus hook ownership, kernel log plus module scan, or process/socket correlation. Preserve exact plugin output lines as source pointers.
