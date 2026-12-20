---
name: zeek
description: "Protocol-aware network analysis engine that converts raw PCAP or live traffic into structured logs (conn.log, dns.log, http.log, ssl.log, files.log, etc.)."
license: BSD-3-Clause
compatibility: "Linux/macOS primary; zeek.org."
metadata:
  author: AeonDave
  version: "2.1"
---

# Zeek

PCAP → structured protocol logs. Extracts DNS, HTTP, TLS, files, connections into queryable log files.

## Installation

```bash
# Debian/Ubuntu/Kali
sudo apt install zeek
# or
sudo apt install zeek-core zeekctl

# macOS
brew install zeek

# Docker (no install)
docker run -v $(pwd):/pcap -w /pcap zeek/zeek zeek -r capture.pcap

# Verify
zeek --version
```

---

## Basic Usage

```bash
# Independent runs, separate output directories. Start from the capture directory.
mkdir tsv && (cd tsv && zeek -r ../capture.pcap)
mkdir json && (cd json && zeek -r ../capture.pcap LogAscii::use_json=T)

# Live capture
zeek -i eth0 -C   # -C ignores checksum errors (common on virtualized interfaces)

# Apply the site-specific local policy if available, separately from the baseline
mkdir site && (cd site && zeek -r ../capture.pcap local)
```

---

## Log Files Reference

Run each offline analysis in a fresh directory. Record the version, loaded policy and checksum handling. Log creation and optional fields depend on the enabled analyzers, policy and observed packets.

| Log file | Content |
|----------|---------|
| `conn.log` | Observed flows: IPs, ports, bytes, duration, state |
| `dns.log` | DNS queries and responses — domains, record types, answers |
| `http.log` | HTTP requests/responses — method, URI, host, user-agent, status, mime |
| `ssl.log` | TLS handshakes — SNI, certificate subject, version, cipher |
| `x509.log` | Certificate details — subject, issuer, validity |
| `files.log` | File observations; hashes and extraction status depend on analyzers |
| `smtp.log` | Email metadata |
| `ftp.log` | FTP commands and responses |
| `ssh.log` | SSH connection details |
| `dhcp.log` | DHCP requests/leases |
| `weird.log` | Protocol anomalies — malformed packets, unusual behavior |
| `notice.log` | Zeek-generated alerts (scanning, brute force, etc.) |
| `capture_loss.log` | [Estimated measurement loss](https://docs.zeek.org/en/current/scripts/policy/misc/capture-loss.zeek.html), not an exact interface drop count |

---

## zeek-cut: Fast Log Querying

Run the `zeek-cut` examples inside the TSV output directory, keeping the headers. For JSON use the [field and transaction examples](references/forensic-log-pivoting.md#file-correlation). Compare runs using packet evidence rather than assuming matching `uid` values.

```bash
# Extract specific fields from conn.log
cat conn.log | zeek-cut id.orig_h id.resp_h id.resp_p proto resp_bytes

# Extract DNS query names
cat dns.log | zeek-cut query

# Top DNS queries
cat dns.log | zeek-cut query | sort | uniq -c | sort -rn | head 20

# HTTP hostnames + URIs
cat http.log | zeek-cut host uri | sort -u

# TLS SNI names
cat ssl.log | zeek-cut server_name | sort | uniq -c | sort -rn

# Unique destination IPs + ports
cat conn.log | zeek-cut id.resp_h id.resp_p | sort -u
```

---

## Investigation Workflows

### Workflow 1: PCAP quick triage

```bash
zeek -r capture.pcap 2>zeek.stderr || exit 1

# Largest individual flows by originator payload bytes, not totals per host
cat conn.log | zeek-cut id.orig_h orig_bytes | sort -t$'\t' -k2 -rn | head 10

# Top destinations
cat conn.log | zeek-cut id.resp_h id.resp_p | sort | uniq -c | sort -rn | head 20

# Protocols seen
cat conn.log | zeek-cut proto | sort | uniq -c

# Connection states (S1=established, RSTO=reset, SF=normal close, etc.)
cat conn.log | zeek-cut conn_state | sort | uniq -c | sort -rn
```

### Workflow 2: DNS analysis

```bash
# All queried domains
cat dns.log | zeek-cut query | sort | uniq -c | sort -rn

# Count DNS records by observed responder port; a port alone does not identify a protocol.
zeek-cut id.resp_p < dns.log | sort | uniq -c | sort -rn

# Unusually long DNS names (tunneling indicator)
cat dns.log | zeek-cut query | awk 'length($0) > 50'

# Answers may include non-address records. Exclude only the default unset marker.
zeek-cut query answers < dns.log | awk -F '\t' '$2 != "-"'

# Default TSV unset marker: keep missing codes distinct from DNS error responses.
zeek-cut query rcode_name answers < dns.log | awk -F '\t' '
  $2 == "-"       { print "no code observed", $1; next }
  $2 != "NOERROR" { print $2, $1; next }
                    { print "NOERROR", $1, $3 }'

# Match the exact query field, not a substring of the answer.
zeek-cut ts query answers < dns.log | awk -F '\t' 'tolower($2) == "example.test"'
```

### Workflow 3: HTTP analysis

```bash
# All HTTP hosts + URIs
cat http.log | zeek-cut host uri method status_code | head 50

# Filter by the named field before interpreting content or intent
zeek-cut method host uri < http.log | awk -F '\t' '$1 == "POST"'

# User agents (malware often uses static or unusual UAs)
cat http.log | zeek-cut user_agent | sort | uniq -c | sort -rn

# File downloads
cat http.log | zeek-cut host uri resp_mime_types | grep -v "text/html\|text/css\|image"

# HTTP error responses, not numeric substrings in hostnames or paths
zeek-cut host uri status_code < http.log | awk -F '\t' '$3 ~ /^[45][0-9][0-9]$/'

# Find specific string in URIs
cat http.log | zeek-cut uri | grep -i "shell\|cmd\|upload\|admin\|backdoor"
```

### Workflow 4: TLS/SSL certificate analysis

```bash
# SNI names (what domains TLS connections go to)
cat ssl.log | zeek-cut server_name | sort | uniq -c | sort -rn

# Validation errors when the policy logs this field; not a self-signature test
zeek-cut server_name validation_status < ssl.log | awk -F '\t' '$2 != "-" && $2 != "ok"'

# TLS version distribution (look for old TLS 1.0/1.1)
cat ssl.log | zeek-cut version | sort | uniq -c

# Certificate subject (from x509.log)
cat x509.log | zeek-cut certificate.subject certificate.issuer | head 20

# Only if the loaded policy supplies these optional fingerprint fields
cat ssl.log | zeek-cut ja3 ja3s server_name | sort -u
```

### Workflow 5: File extraction

```bash
# Check available columns before requesting optional hashes or extraction metadata
zeek-cut fuid source filename mime_type seen_bytes missing_bytes < files.log
# For extraction and completeness checks see the file analysis reference below.

# Find by MIME type
cat files.log | zeek-cut filename mime_type | grep -i "application/x-executable\|application/x-dosexec\|application/zip"
```

### Workflow 6: Anomaly detection

```bash
# Aggregate observed anomaly names without assuming optional peer metadata
zeek-cut name < weird.log | sort | uniq -c | sort -rn

# Short observed durations; exclude unset values. Duration alone does not classify behavior.
zeek-cut id.orig_h id.resp_h duration < conn.log | awk -F '\t' '$3 != "-" && $3 < 0.1'

# Connection starts per endpoint pair and port in time order, with the mean interval
zeek-cut ts id.orig_h id.resp_h id.resp_p < conn.log | sort -n | awk -F '\t' '{k=$2" > "$3":"$4; n[k]++; if (t[k]) {d=$1-t[k]; s[k]+=d; c[k]++}; t[k]=$1} END {for (k in n) if (c[k]>=2) printf "%s starts=%d mean=%.1fs\n", k, n[k], s[k]/c[k]}'
zeek-cut ts < conn.log | TZ=UTC gawk '{print strftime("%Y-%m-%d %H:%M", $1)}' | sort | uniq -c
# Mean and standard deviation per tuple: periodic.zeek in the log reference.

# Large observed payloads (inspect direction and application before inferring transfer purpose)
cat conn.log | zeek-cut id.orig_h id.resp_h orig_bytes resp_bytes | \
  awk -F'\t' '($3 != "-" && $3 > 1000000) || ($4 != "-" && $4 > 1000000)' | sort -t$'\t' -k3 -rn
```

### Workflow 7: Credential and sensitive data hunting

```bash
# HTTP Basic Auth (base64 credentials in headers)
cat http.log | zeek-cut host uri username password | grep -v "^-"

# FTP credentials
cat ftp.log | zeek-cut user password | grep -v "^-\|-$"

# SMTP from/to
cat smtp.log | zeek-cut mailfrom rcptto | grep -v "^-"
```

---

## Common Field Reference

**conn.log key fields:**
```
ts            - timestamp
uid           - unique connection ID (pivot key)
id.orig_h     - source IP
id.orig_p     - source port
id.resp_h     - destination IP
id.resp_p     - destination port
proto         - tcp/udp/icmp
service       - detected protocol
duration      - connection duration
orig_bytes    - bytes sent by originator
resp_bytes    - bytes sent by responder
conn_state    - S1/SF/S0/REJ/RSTO etc
history       - per-direction packet history flags (SYN, ACK, data, FIN, RST)
missed_bytes   - bytes Zeek estimates it did not see (gap or checksum drop)
```

**conn_state values (what the sensor observed, not why):**
| State | Meaning |
|-------|---------|
| `SF` | Established and closed normally |
| `S0` | SYN seen, no reply seen (host down, filtered, or one-sided capture) |
| `S1` | Established, termination not yet seen (ongoing or truncated capture) |
| `S2`/`S3` | Originator / responder closed first |
| `REJ` | Attempt rejected (RST) |
| `RSTO`/`RSTR` | Reset by originator / responder after establishment |
| `OTH` | Mid-stream traffic without a SYN |

For `conn_state` interpretation and incomplete captures, use [connection evidence](references/forensic-log-pivoting.md#connection-state).

## Cross-Log Correlation via UID

Use exact field equality within a single analysis run. A connection can have many HTTP transactions and files. A file ID (`fuid`) is not a connection ID (`uid`). For JSON or older files schemas, use [log correlation](references/forensic-log-pivoting.md#file-correlation).

```bash
conn_id='CuV6ij35YMRJBbIEr1'  # from this run's conn.log; UID is read-only in Bash
zeek-cut uid id.orig_h id.resp_h < conn.log | awk -F '\t' -v id="$conn_id" '$1 == id'
zeek-cut uid trans_depth host uri method < http.log | awk -F '\t' -v id="$conn_id" '$1 == id'
```

## Quick Tricks

```bash
# Search logged URIs only; these are not request bodies
cat http.log | zeek-cut uri | grep -iE "token|secret|key|indicator"

# Find cleartext credentials in HTTP
cat http.log | zeek-cut host uri username password | awk -F'\t' '$4 != "-"'

# Group connection starts into UTC minutes. Log write order need not be start order.
zeek-cut ts < conn.log | TZ=UTC gawk '$1 != "-" {print strftime("%Y-%m-%d %H:%M", $1)}' | sort | uniq -c

# Extract all domains ever queried
cat dns.log | zeek-cut query | sort -u > all_domains.txt
```

---

## Integration

| Tool | Use case |
|------|---------|
| `wireshark` / `tshark` | Deep packet inspection after Zeek identifies the session |
| `tcpdump` | Initial PCAP acquisition |
| `strings` / `binwalk` | Analyze extracted files from `files.log` |
| `jq` | Parse JSON-format Zeek logs |
| `yara` | Scan extracted file objects for malware signatures |
| `openssl` | Inspect certificate details from x509.log |

## Resources

| File | When to load |
|------|--------------|
| [references/forensic-log-pivoting.md](references/forensic-log-pivoting.md) | Load for the log field reference, per-transaction file joins, connection states, periodicity and DNS tunneling scripts, JA3 setup |
