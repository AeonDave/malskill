# Pivot across Zeek logs

Keep each capture, policy and analysis run separate. Record the Zeek version, checksum handling, sensor location and capture interval. Check `#fields`, `#types`, `#separator` and `#unset_field` in TSV logs before using `zeek-cut`. For newline-delimited JSON use `jq`; optional fields may be absent. One record does not define the schema for the run.

## Select the evidence fields

| Question | Fields to preserve | Interpretation limit |
|---|---|---|
| Which peer sent data? | `conn.log`: `uid`, `id.orig_h`, `id.resp_h`, ports, `proto`, `orig_bytes`, `resp_bytes`, `missed_bytes` | Originator is a flow role, not necessarily the authenticated user. |
| Which name resolved? | [`dns.log`](https://docs.zeek.org/en/current/reference/logs/dns.html): `uid`, `trans_id`, `query`, `qtype_name`, `rcode_name`, `answers`, `TTLs` | `NOERROR` need not include an address. An absent code is not an NXDOMAIN reply. |
| Which HTTP exchange carried a file? | [`http.log`](https://docs.zeek.org/en/current/scripts/base/protocols/http/main.zeek.html): `uid`, `trans_depth`, `method`, `host`, `uri`, `status_code`, `orig_fuids`, `resp_fuids` | An HTTP status alone does not establish a complete transfer. |
| What did the TLS sensor observe? | `ssl.log`: `uid`, `server_name`, `version`, `cipher`, `resumed`, `established` | A resumed handshake or incomplete capture can lack certificate details. |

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
| `OTH` | Midstream traffic without a SYN; check for partial capture. |

`orig_bytes` and `resp_bytes` describe payload, not wire volume. A gap or a missing byte count is not a measured zero. Compare with packet counts and raw packets when estimates disagree.

## File correlation

In [current files.log](https://docs.zeek.org/en/current/scripts/base/frameworks/files/main.zeek.html), `fuid` identifies a file observation and optional `uid` identifies a connection. [Older schemas](https://docs.zeek.org/en/v6.0.9/scripts/policy/frameworks/files/deprecated-txhosts-rxhosts-connuids.zeek.html) can carry a set of `conn_uids`. Preserve the full set and match exact membership.

```bash
# In one JSON run directory, choose an observed connection and transaction.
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

This example excludes failed and incomplete TCP connections. Inspect those separately. A count alone says nothing about spacing. Compare periodic clusters with expected polling, update jobs, NAT and capture gaps before inferring automation. For large logs, partition or externally sort rather than slurping the entire file.

## DNS and TLS corroboration

- Match DNS requests and responses with connection, transaction ID, query and time. Separate missing replies from negative response codes. Group by a known zone or a public-suffix-aware registrable domain, not the last two labels. Compare label length, entropy, record type, frequency and response size against the client's baseline. TXT records, large EDNS responses and long CDN names are not independently evidence of tunneling.
- Check the actual TLS fields and policy before relying on certificate metadata, validation status or optional JA3/JA3S fields. Correlate a fingerprint with destination, server name, certificate and endpoint process. Shared libraries can generate the same fingerprint across applications; a matching hash does not identify a malware family.
