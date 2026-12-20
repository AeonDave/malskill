# Pivot across Zeek logs

Keep each capture, policy and analysis run separate. Record the Zeek version, checksum handling, sensor location and capture interval. Check `#fields`, `#types`, `#separator` and `#unset_field` in TSV logs before using `zeek-cut`. For newline-delimited JSON use `jq`; optional fields may be absent. One record does not define the schema for the run.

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
# Work in a new directory when generating JSON logs.
zeek -r capture.pcap LogAscii::use_json=T
conn_id='Cexample'
jq -c --arg id "$conn_id" 'select(.uid == $id) | {ts,uid,trans_depth,host,uri,status_code,resp_fuids}' http.log
jq -c --arg id "$conn_id" 'select(.uid == $id or ((.conn_uids // []) | index($id) != null)) | {ts,fuid,source,filename,seen_bytes,total_bytes,missing_bytes,overflow_bytes,extracted_cutoff}' files.log
```

A reused HTTP connection can carry multiple transactions. Narrow the match with `trans_depth` and the request or response file IDs, not just `uid`. For [file extraction](https://docs.zeek.org/en/current/frameworks/file-analysis.html), use a separate run directory:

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
