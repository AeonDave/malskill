# Pivot across Zeek logs

Keep each capture, policy and analysis run separate. Record the Zeek version, checksum handling, sensor location and capture interval. Check `#fields`, `#types`, `#separator` and `#unset_field` in TSV logs before using `zeek-cut`; it skips the header lines and prints the requested columns per record. For newline-delimited JSON use `jq`; optional fields may be absent. One record does not define the schema for the run.

## Log field reference

Default `#fields` of [Zeek 9.0.2](https://docs.zeek.org/en/current/reference/logs.html), read from a local run. Policy and analyzers add or drop columns; verify against the headers of the run being analyzed.

| Log | Fields |
|---|---|
| `conn.log` | ts uid id.orig_h id.orig_p id.resp_h id.resp_p proto service duration orig_bytes resp_bytes conn_state local_orig local_resp missed_bytes history orig_pkts orig_ip_bytes resp_pkts resp_ip_bytes tunnel_parents ip_proto |
| `dns.log` | ts uid id.orig_h id.orig_p id.resp_h id.resp_p proto trans_id rtt query qclass qclass_name qtype qtype_name rcode rcode_name AA TC RD RA Z answers TTLs rejected opcode opcode_name |
| `http.log` | ts uid id.orig_h id.orig_p id.resp_h id.resp_p trans_depth method host uri referrer version user_agent origin request_body_len response_body_len status_code status_msg info_code info_msg tags username password proxied orig_fuids orig_filenames orig_mime_types resp_fuids resp_filenames resp_mime_types |
| `ssl.log` | ts uid id.orig_h id.orig_p id.resp_h id.resp_p version cipher curve server_name resumed last_alert next_protocol established ssl_history cert_chain_fps client_cert_chain_fps sni_matches_cert |
| `files.log` | ts fuid uid id.orig_h id.orig_p id.resp_h id.resp_p source depth analyzers mime_type filename duration local_orig is_orig seen_bytes total_bytes missing_bytes overflow_bytes timedout parent_fuid md5 sha1 sha256 extracted extracted_cutoff extracted_size |

Stock 9.0.2 `ssl.log` has no `ja3`, `ja3s`, `subject`, `issuer` or `validation_status`: certificate details are in `x509.log`, and JA3/JA3S come from a package (see below). `files.log` hashes are `-` unless the matching hash analyzer ran.

## Connection state

Interpret [`conn_state`](https://docs.zeek.org/en/current/scripts/base/protocols/conn/main.zeek.html) as observed by this sensor. Check `proto`, `history`, `missed_bytes`, direction and capture boundaries before assigning a cause.

| TCP state | Supported reading |
|---|---|
| `S0` | Attempt seen, no reply seen. Missing return traffic is not proof of filtering or downtime. |
| `S1` | Established; termination not observed. |
| `SF` | Normal establishment and termination. Does not prove a successful application transaction. |
| `S2` / `S3` | Only the originator / responder side was seen closing. |
| `REJ` | Attempt rejected. Determine where the rejection originated before attributing it to a host. |
| `RSTO` / `RSTR` | Established connection reset by the originator / responder. |
| `RSTOS0` | Originator sent SYN then RST; no SYN-ACK seen. |
| `OTH` | Midstream traffic without a SYN; check for partial capture. |

`orig_bytes` and `resp_bytes` describe payload, not wire volume. A gap or a missing byte count is not a measured zero. Compare with packet counts and raw packets when estimates disagree.

## File correlation

In [current files.log](https://docs.zeek.org/en/current/scripts/base/frameworks/files/main.zeek.html), `fuid` identifies a file observation and optional `uid` identifies a connection. [Older schemas](https://docs.zeek.org/en/v6.0.9/scripts/policy/frameworks/files/deprecated-txhosts-rxhosts-connuids.zeek.html) can carry a set of `conn_uids`. Preserve the full set and match exact membership.

```bash
# Work in a new directory when generating JSON logs.
zeek -r capture.pcap LogAscii::use_json=T
conn_id='Cexample'
jq -c --arg id "$conn_id" 'select(.uid == $id) | {ts,uid,trans_depth,method,host,uri,status_code,request_body_len,response_body_len,orig_fuids,resp_fuids}' http.log
jq -c --arg id "$conn_id" 'select(.uid == $id or ((.conn_uids // []) | index($id) != null)) | {ts,fuid,source,filename,seen_bytes,total_bytes,missing_bytes,overflow_bytes,extracted_cutoff}' files.log
```

The second query lists connection-level candidates. For a reused connection, select one transaction and retain the direction of each file. Require exactly one transaction record and a fresh output directory for the intermediate result:

```bash
jq -es --arg id "$conn_id" --argjson depth 1 '
  map(select(.uid == $id and .trans_depth == $depth))
  | if length == 1 then .[0] else error("Expected one HTTP transaction") end
' http.log > transaction.json &&
jq -c --slurpfile tx transaction.json '
  . as $file
  | (["request", $tx[0].orig_fuids], ["response", $tx[0].resp_fuids])
  | select((.[1] // []) | index($file.fuid) != null)
  | {direction: .[0], fuid: $file.fuid, bytes: $file.seen_bytes, missing: $file.missing_bytes}
' files.log
```

For large logs, preselect the connection before slurping. Missing file IDs leave the transaction-to-file link unresolved. For [file extraction](https://docs.zeek.org/en/current/frameworks/file-analysis.html), use a separate run directory:

```bash
zeek -r capture.pcap policy/frameworks/files/extract-all-files.zeek FileExtract::prefix=extracted/
```

Match extracted files against **that run's** log. Check missing or overflow bytes, timeout, extraction cutoff and expected size. A digest of a partial extraction identifies only that partial file. Hash fields require the corresponding analyzer.

## zeek-cut cheatsheet

Run inside the TSV output directory. `zeek-cut` prints the requested columns in order, tab-separated.

```bash
cat conn.log | zeek-cut ts id.orig_h id.orig_p id.resp_h id.resp_p proto service duration orig_bytes resp_bytes conn_state
cat dns.log  | zeek-cut ts uid query qtype_name rcode_name answers TTLs
cat http.log | zeek-cut ts uid trans_depth method host uri status_code user_agent resp_mime_types resp_fuids
cat ssl.log  | zeek-cut ts uid server_name version cipher resumed established cert_chain_fps
cat files.log | zeek-cut ts fuid source mime_type filename seen_bytes total_bytes missing_bytes extracted
cat weird.log | zeek-cut name peer | sort | uniq -c | sort -rn
```

## Timing and periodicity

For a bounded JSON capture, compare sorted start times per originator, responder, service port and transport. Source ports often change between attempts.

```bash
jq -s '
  map(select((.ts | type) == "number" and .proto == "tcp" and .conn_state == "SF"))
  | group_by([.["id.orig_h"], .["id.resp_h"], .["id.resp_p"], .proto])[]
  | select(length >= 3) | sort_by(.ts)
  | {src: .[0]["id.orig_h"], dst: .[0]["id.resp_h"], port: .[0]["id.resp_p"],
     intervals: [range(1; length) as $i | .[$i].ts - .[$i-1].ts]}
' conn.log
```

For repeated use, load a script that keeps the start times per tuple and reports count, mean interval and standard deviation at the end of the run. Checked with Zeek 9.0.2 on a synthetic capture of 14 connections spaced 10 s apart (`starts=14 mean=10.060s sd=0.000s`):

```zeek
# periodic.zeek: zeek -r capture.pcap periodic.zeek
global start_times: table[addr, addr, port] of vector of time &default = vector();

event connection_established(c: connection)
	{
	start_times[c$id$orig_h, c$id$resp_h, c$id$resp_p] += vector(network_time());
	}

event zeek_done()
	{
	for ( [src, dst, dport] in start_times )
		{
		local times: vector of time = sort(start_times[src, dst, dport]);
		if ( |times| < 3 )
			next;
		local gaps: vector of interval = vector();
		for ( i in times )
			if ( i > 0 )
				gaps += vector(times[i] - times[i-1]);
		local total: double = 0.0;
		for ( g in gaps )
			total += interval_to_double(gaps[g]);
		local mean = total / |gaps|;
		local variance: double = 0.0;
		for ( g in gaps )
			{
			local d = interval_to_double(gaps[g]) - mean;
			variance += d * d;
			}
		print fmt("%s -> %s:%s starts=%d mean=%.3fs sd=%.3fs", src, dst, dport, |times|, mean, sqrt(variance / |gaps|));
		}
	}
```

Zeek interval arithmetic does not multiply intervals: convert with `interval_to_double`. This example excludes failed and incomplete TCP connections because it only counts `connection_established`; inspect those separately. A count alone says nothing about spacing. Compare periodic clusters with expected polling, update jobs, NAT and capture gaps before inferring automation. For large logs, partition or externally sort rather than slurping the entire file.

## DNS and TLS corroboration

```bash
# Queries and their answers; TSV unset marker is "-". Separate missing replies from error codes.
zeek-cut query qtype_name rcode_name answers < dns.log | awk -F '\t' '$3 == "-" {print "no code observed", $1; next} $3 != "NOERROR" {print $3, $1; next} {print "NOERROR", $1, $4}'

# Long names: tunneling often encodes data in labels. Baseline against the client's CDN and telemetry names.
zeek-cut query < dns.log | awk 'length > 50' | sort | uniq -c | sort -rn

# Query volume per registrable domain (last two labels here; use a public-suffix list for multi-label suffixes)
zeek-cut query < dns.log | awk -F. '{print $(NF-1)"."$NF}' | sort | uniq -c | sort -rn | head

# Record types and response sizes
zeek-cut qtype_name < dns.log | sort | uniq -c | sort -rn
zeek-cut query answers < dns.log | awk -F '\t' 'length($2) > 200 {print length($2), $1}' | sort -rn | head

# Label entropy over a threshold, then compare against the same client's baseline
zeek-cut query < dns.log | python3 -c "
import sys, math, collections
for line in sys.stdin:
    line = line.strip()
    if not line: continue
    freq = collections.Counter(line)
    entropy = -sum((c/len(line)) * math.log2(c/len(line)) for c in freq.values())
    if entropy > 4.0 and len(line) > 30:
        print(f'{entropy:.2f} {line}')
" | sort -rn | head 20
```

Match DNS requests and responses with connection, transaction ID, query and time. Separate missing replies from negative response codes. TXT records, large EDNS responses and long CDN names are not independently evidence of tunneling.

For responses above a size threshold, a small script reports the client and query. It fires on a 537-byte TXT response in a local test; treat size as a lead, not a verdict:

```zeek
# dns-large-responses.zeek: zeek -r capture.pcap dns-large-responses.zeek
event dns_message(c: connection, is_orig: bool, msg: dns_msg, len: count)
	{
	if ( ! is_orig && len > 512 )
		print fmt("Large DNS response: %s %s len=%d", c$id$orig_h, c$dns$query, len);
	}
```

For TLS, check the actual fields and policy before relying on certificate metadata: stock `ssl.log` has `server_name`, `version`, `cipher`, `resumed`, `established` and `cert_chain_fps`; certificate subject, issuer and validity live in `x509.log`. JA3 (client hello) and JA3S (server hello) need a package such as [`salesforce/ja3`](https://github.com/salesforce/ja3) (`zkg install https://github.com/salesforce/ja3`), which adds `ja3`/`ja3s` to `ssl.log`:

```bash
zeek-cut ja3 ja3s server_name < ssl.log | sort -u
zeek-cut ja3 < ssl.log | sort | uniq -c | sort -rn
```

Correlate a fingerprint with destination, server name, certificate and endpoint process. Shared libraries generate the same fingerprint across applications, and fingerprint databases go stale: verify any hash against a current source before naming a tool or family. A matching hash alone does not identify malware.

## Grep patterns on TSV logs

```bash
# An address or indicator across the run's logs
grep -F "192.0.2.53" conn.log dns.log http.log ssl.log

# Credentials or tokens visible in cleartext protocols
grep -i -E "passw|token|secret" http.log ftp.log

# Long base64-like runs in URIs or query names
zeek-cut uri < http.log | grep -E "[A-Za-z0-9+/]{40,}={0,2}"

# Executable or archive downloads by extension
zeek-cut uri < http.log | grep -iE "\.(exe|dll|ps1|bat|sh|zip|iso)$"
```
