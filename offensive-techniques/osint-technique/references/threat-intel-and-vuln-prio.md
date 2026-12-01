# Threat Intel Sources & Vulnerability Prioritization

Load for threat-intel feeds, CTI/PIR assessment, bulk CVE prioritization, or disclosed-report mining.

---

## 1. Primary feeds

| Source | URL | Use |
|---|---|---|
| CISA / NSA joint advisories | https://www.cisa.gov/news-events/cybersecurity-advisories | State-actor + critical infra TI |
| CERT-EU, NCSC-UK, JPCERT/CC, CERT-UA | various | Regional TI |
| MISP feeds | https://www.misp-project.org/ | Pivot-ready IOC sharing |
| OpenCTI | https://www.opencti.io/ | CTI knowledge graph |
| Malpedia | https://malpedia.caad.fkie.fraunhofer.de/ | Family YARA + refs |
| ThreatFox | https://threatfox.abuse.ch/ | C2 IOCs |
| URLHaus | https://urlhaus.abuse.ch/ | Live malware URLs |
| SSLBL | https://sslbl.abuse.ch/ | Malicious TLS certs / JA3 |
| MalwareBazaar | https://bazaar.abuse.ch/ | Hash-based samples |
| PhishTank, OpenPhish | https://www.phishtank.com/, https://openphish.com/ | Phishing URLs |

## CTI/PIR assessment

- Frame a decision question: who must decide what, and by when; bound scope and time horizon.
- Record relevant data with source/locator, collection time, provenance, confidence, and competing explanations; separate observation from inference.
- State the assessment's validity window or expiry and reassessment trigger; name the intended recipient and dissemination channel.
- Follow agreed recipient and handling rules; do not assume a default TLP marking. See [NIST SP 800-150](https://doi.org/10.6028/NIST.SP.800-150) and [FIRST TLP 2.0](https://www.first.org/tlp/).

## 2. Sandboxes & sample triage

- Static: `pefile`, `FLOSS`, `capa`.
- Similarity: SSDEEP, TLSH (cluster variants).
- Sandboxes: ANY.RUN, Hybrid Analysis, CAPE, Tria.ge.
- Intelligence: Intezer (code reuse), VirusTotal.
- TLS fingerprints: JA3 (legacy), JA4 (current).

**VirusTotal caution:** uploads become public + searchable. Never upload sensitive client artifacts. Use VT Enterprise private retrohunt or local YARA instead.

---

## 3. Vulnerability prioritization sources

| Source | URL | Signal |
|---|---|---|
| NVD | https://services.nvd.nist.gov/rest/json/cves/2.0 | CVE records, affected configurations and attributed severity metrics |
| EPSS | https://api.first.org/data/v1/epss / CSV: https://epss.cyentia.com/epss_scores-current.csv.gz | 0.0-1.0 prob exploit in 30 days, daily update |
| CISA KEV | https://www.cisa.gov/sites/default/files/feeds/known_exploited_vulnerabilities.json | Proven exploited + federal due dates |
| Vulncheck KEV | https://vulncheck.com/kev | Expanded KEV (more than CISA) |
| ExploitDB | https://www.exploit-db.com/, offline `searchsploit` | Public PoC code |
| Metasploit | `msfconsole -q -x "search cve:CVE-...; exit"` | Automation availability |
| Trickest CVE→PoC | https://github.com/trickest/cve | Auto-mapped CVE → public repos |
| InTheWild.io | https://inthewild.io/ | Community ITW tracker |
| OpenCVE | https://www.opencve.io/ | Timeline + watchlist + alerts |
| GitHub Security Advisories | https://github.com/advisories | Ecosystem-scoped |
| OSV.dev | https://osv.dev/ | Open-source DB, JSON API |
| Tenable Research | https://www.tenable.com/research | Vendor enrichment |
| Qualys ThreatPROTECT | https://threatprotect.qualys.com/ | Vendor enrichment |

### 3.1 Select CVEs

For applicability, support status, KEV/ransomware interpretation and asset priority, load [cve-search](../../../knowledge-offensive/cve-search/SKILL.md). Scanner output supplies candidates, not an applicability verdict; retain the original asset/template evidence.

Choose one input:

```bash
printf '%s\n' CVE-2024-3400 > cves.txt
```

```bash
jq -rs '[.[] | .info.classification["cve-id"][]? | strings | ascii_upcase] | unique[]' nuclei.jsonl > cves.txt
```

### 3.2 Enrich a small batch

Use Bash, curl and jq. Run in a fresh output directory to retain response bodies and retrieval times. HTTP, TLS and malformed-response failures produce `source_error`; a valid empty lookup remains distinct. This is enrichment, not a risk-sorted remediation queue.

```bash
set -euo pipefail
mkdir -p intel
fetch_json() {
  printf '%s\t%s\t%s\n' "$(date -u +%FT%TZ)" "$1" "$2.raw" >> intel/sources.tsv
  if curl -fLsS --connect-timeout 10 --max-time 60 "$1" -o "$2.raw" &&
     jq -es "length == 1 and (.[0] | ($3))" "$2.raw" >/dev/null; then
    cp "$2.raw" "$2"
  else
    printf 'source_error: %s\n' "$1" >&2
    printf 'null\n' > "$2"
  fi
}
fetch_json 'https://www.cisa.gov/sites/default/files/feeds/known_exploited_vulnerabilities.json' intel/kev.json \
  '(.vulnerabilities | type == "array") and (.count == (.vulnerabilities | length)) and
   all(.vulnerabilities[]; (.cveID | type == "string") and (.cveID | test("^CVE-[0-9]{4}-[0-9]{4,19}$")))'
: > intel/enriched.jsonl
while IFS= read -r CVE; do
  CVE=${CVE%$'\r'}
  [[ "$CVE" =~ ^CVE-[0-9]{4}-[0-9]{4,19}$ ]] || { printf 'Invalid CVE: %s\n' "$CVE" >&2; exit 1; }
  fetch_json "https://api.first.org/data/v1/epss?cve=$CVE" "intel/$CVE.json" \
    '.status == "OK" and (.data | type == "array") and .offset == 0 and (.total == (.data | length)) and
     all(.data[]; (.cve | type == "string") and (.date | type == "string") and
         ((.epss | tonumber) >= 0) and ((.epss | tonumber) <= 1))'
  jq -nc --arg c "$CVE" --slurpfile k intel/kev.json --slurpfile e "intel/$CVE.json" '
    $k[0] as $k | $e[0] as $e |
    ([$k.vulnerabilities[]? | select(.cveID == $c)][0]) as $hit |
    ([$e.data[]? | select(.cve == $c)][0]) as $score |
    {cve: $c,
     kev: (if $k == null then "source_error" elif $hit == null then "not_listed" else "listed" end),
     ransomware: $hit.knownRansomwareCampaignUse,
     kev_date_added: $hit.dateAdded, required_action: $hit.requiredAction, due_date: $hit.dueDate,
     epss_status: (if $e == null then "source_error" elif $score == null then "not_scored" else "scored" end),
     epss: (if $score == null then null else ($score.epss | tonumber) end), epss_date: $score.date}' \
    >> intel/enriched.jsonl
done < cves.txt
```

For large inventories, join CVE IDs against one dated [EPSS daily CSV](https://www.first.org/epss/data) and one KEV snapshot; the [EPSS API](https://api.first.org/epss) is for individual lookups or small batches. Keep missing enrichment and source errors visible for follow-up. Preserve KEV and ransomware fields when building a queue, then apply the asset decisions in `cve-search`; sorting only EPSS discards known-exploitation evidence.

### 3.3 Product lifecycle lookup

The [endoflife.date v1 API](https://endoflife.date/docs/api/v1/) exposes `GET https://endoflife.date/api/v1/products/<product>/`. Preserve `generated_at`/`last_modified` and read `result.labels` and `result.links.releasePolicy` before interpreting its release fields. Vendor confirmation and asset/cycle matching follow `cve-search` above.

```bash
set -euo pipefail
curl -fLsS --connect-timeout 10 --max-time 60 https://endoflife.date/api/v1/products/python/ -o python-lifecycle.json
jq -es 'length == 1 and (.[0].result.releases | type == "array")' python-lifecycle.json >/dev/null
jq '{generated_at, last_modified, product: .result.name, labels: .result.labels,
     release_policy: .result.links.releasePolicy,
     releases: [.result.releases[] | {name, releaseDate, isEol, eolFrom,
                isEoas, eoasFrom, isEoes, eoesFrom, isMaintained, latest}]}' python-lifecycle.json
```

`name` identifies the cycle; `latest` is an object. Keep status booleans (`isEol`, `isEoas`, optional `isEoes`) separate from dates (`eolFrom`, `eoasFrom`, `eoesFrom`); missing/null dates or fields do not establish support. `isMaintained` describes the catalog's cycle, not this installation's entitlement or patch state.

---

## 4. HackerOne disclosed reports — `scripts/h1_reference.py`

Pull community-validated findings as reference. No API key, public GraphQL.

### 4.1 Modes
```bash
# Top voted — validated techniques baseline
python3 scripts/h1_reference.py --top-voted --limit 25

# Top bounty — business-impact framing
python3 scripts/h1_reference.py --top-bounty --limit 10

# Keyword search across pages (50 results/page hard cap)
python3 scripts/h1_reference.py --top-voted --query "SSRF" --pages 10
python3 scripts/h1_reference.py --top-voted --query "auth bypass|OAuth|OIDC" --pages 5
python3 scripts/h1_reference.py --top-voted --query "open redirect" --pages 5

# Severity filter (client-side)
python3 scripts/h1_reference.py --top-bounty --severity critical high --pages 3

# Program-specific
python3 scripts/h1_reference.py --program gitlab --pages 5
python3 scripts/h1_reference.py --lookup-program gitlab    # handle → team ID

# JSON for piping
python3 scripts/h1_reference.py --top-voted --query "XSS" --pages 5 --json | jq '.[].report.url'
```

### 4.2 When to run
- Session start: `--top-voted` for high-signal baseline.
- After tech-stack identified: `--query "<tech>" --pages 10`.
- Before probing a class: `--query "SSRF|XXE|SSTI" --pages 5`.
- Report writing: `--query "<vuln>" --top-bounty` for severity/bounty comparables.

### 4.3 H1 GraphQL quirks (handled by the script)
- Hard 50 results/page regardless of `first:` value — use `--pages` for breadth.
- `disclosed_at` field crashes when combined with substate filter — omitted.
- Sort + substate filter combo crashes — script auto-routes around.

---

## 5. Hard rules
- VirusTotal uploads are public — never upload client material.
- Cache KEV + EPSS daily for repeatable triage.
- Disclosed reports = inspiration, not vuln confirmation against target.
- Always cross-check vendor advisory before claiming CVE applicability.
