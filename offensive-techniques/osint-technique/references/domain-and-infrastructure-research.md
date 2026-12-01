# Domain & Infrastructure Research

Domain/IP OSINT maps observed services, historical changes and candidate infrastructure relationships. Attribute ownership or operation separately from technical overlap.

## Research Objectives

- **Subdomain discovery**: What subdomains exist under a target domain?
- **Service enumeration**: What ports/services are exposed (HTTP, SSH, databases)?
- **Historical tracking**: How has infrastructure changed over time?
- **Ownership mapping**: Who owns the IP blocks, hosting provider?
- **Related infrastructure**: Are other domains/IPs under the same owner?
- **C2 infrastructure**: For threat actors, build pivots from known C2 domains.

---

## Certificate Transparency (CT) Logs

### What They Are

CT logs expose submitted certificates and precertificates. Extract names from SANs and distinguish the logged artifact from a certificate actually served by a host; a logged name does not establish a live service. See [RFC 9162](https://www.rfc-editor.org/rfc/rfc9162.html).

### Tools

- **crt.sh** (crt.sh): Search its indexed CT records for a domain and subdomains; retain the query and coverage limits.
- **Censys Certificates** (search.censys.io/certificates): Similar; allows advanced filtering.
- **Rapid7 Open Data (Sonar)**: bulk internet-wide scan data (FDNS, RDNS, TCP/UDP scans, HTTP(S) responses, X.509 metadata); no CT-log dataset.

### Research Workflow

1. Input target domain (e.g., `example.com`).
2. Output: Candidate names in returned certificates/precertificates (e.g., `api.example.com`, `admin.example.com`, `dev.example.com`); this is not a complete subdomain inventory.
3. **Pivot**: For each subdomain, resolve to IP + check for hosted services (Shodan, Censys).
4. **Timing**: Keep log timestamps, certificate validity and host-observation dates separate; issuance alone does not date deployment.
5. **Reuse**: Pivot on the certificate or public key using the [certificate analysis rules](#ssltls-certificate-analysis). A common CA alone provides no operator linkage.

---

## Passive DNS

Passive DNS exposes the provider's recorded DNS observations. Retain the query, record types, time coverage and pagination; returned history is not a complete account of every past configuration.

### Tools

- **SecurityTrails** (securitytrails.com): Comprehensive PDNS + host history. Input domain → returns IP history, nameserver changes, related domains.
- **DNSDB** (farsightsecurity.com/solutions/dnsdb/): Authoritative passive DNS; subscription required.
- **Rapid7 Sonar DNS data**: Free bulk DNS datasets (older snapshots, less real-time).
- **ZoneFiles Project**: Periodic zone file leaks (incomplete but valuable).

### Research Workflow

1. Input domain → PDNS.
2. Output: Recorded IP associations within the queried dataset and period.
3. **For each relevant IP**: Use reverse-IP datasets for recorded co-hosted names; PTR reverse DNS is a separate published mapping, not a complete hosting inventory.
4. **Nameserver tracking**: Which nameservers has this domain used? Those nameservers may host other domains.
5. **Infrastructure transitions**: Multiple A-record changes suggest migration between hosting providers or load balancing.

---

## Host Enumeration (IP Lookups)

### Shodan & Censys

**Shodan** (shodan.io): Search engine for internet-connected devices. Query by IP/port/hostname/service/SSL certificate fingerprint.

- **Input**: IP address or hostname.
- **Output**: Ports, services, versions, banners, SSL certificate details, geolocation.
- **Filters**: Port-specific searches (`port:22`, `port:3306`), location (`country:US`), service fingerprints (`apache`, `nginx`).

**Censys** (search.censys.io): Similar to Shodan but with different data sources + advanced filtering.

- **Hosts tab**: Search IPs; returns open ports, services, certificates.
- **Certificates tab**: Certificate search; pivot on issuer, subject, serial number.
- **Services tab**: Service-specific searches.

### Complementary Tools

- **BinaryEdge** (binaryedge.io): Internet scanner; similar to Shodan but different dataset (fewer false positives in some regions).
- **FOFA** (fofa.so): Chinese cyberspace search engine; strong Asia-Pacific coverage.
- **ZoomEye** (zoomeye.org): Another Chinese search engine; different dataset.
- **Netlas** (netlas.io): Large-scale HTTP/DNS/certificate pivots.
- **LeakIX**: Search engine for exposed services + leaked credentials.
- **Censys (specific)**: Preferred for certificate analysis + historical records.

### Reverse IP Lookups

- **Reverse IP lookups**: Input IP → candidate domain associations within that provider's observations and time coverage.
- **SecurityTrails**: Reverse IP tool shows domains historically on an IP.
- **MXToolbox** (mxtoolbox.com): Quick reverse IP + whois lookups.

---

## WHOIS & IP Ownership

### WHOIS Lookups

**Domain WHOIS** (registrant info):
- **whois.com** or **ICANN WHOIS lookup**: Returns registrant name, registrar, creation/expiry dates.
- **Privacy warnings**: Most domains now hide registrant via privacy/proxy services; look for reseller indicators.

**IP WHOIS** (ASN, netblock owner):
- **Hurricane Electric BGP Toolkit** (bgp.he.net): Input IP → returns ASN, netblock owner, hosting provider.
- **RIPE NCC RIPEstat** (stat.ripe.net): European IP + ASN data, geolocation, abuse contacts.
- **ARIN whois** (whois.arin.net): North American IP allocations.

### WHOIS History

- **WhoisXML API WHOIS History**: Historical WHOIS records for domain registration changes.
- **Domaintools** (domaintools.com): Domain history, registrant changes, parking history.

---

## ASN / BGP & Internet Measurement

### ASN Lookups

Record the observed BGP origin ASN separately from the IP allocation holder and service operator. A provider ASN can carry unrelated customer workloads; it does not establish a common tenant or product. See [network versus product attribution](dns-vendor-fingerprints.md#edge-fronted-hosts).

- **BGP Toolkit**: Input IP → ASN. Input ASN → all IP prefixes.
- **BGPView** (bgpview.io): ASN lookup, prefix explorer.
- **bgp.tools** (bgp.tools): Clean ASN/IX views, routing details.
- **RIPEstat**: IP/ASN history, routing, geolocation.

### Infrastructure Clustering

- **Find IP A under ASN X**.
- **Enumerate relevant announced prefixes under ASN X** as network-level candidates, not target-owned assets.
- **Check for tenant-specific linkage** before expanding from a shared provider; provider overlap alone is not a reason to map every customer as related.

---

## Favicon & Page Fingerprinting

### Favicon Hash (mmh3)

- **Favicon**: Small image file served with web content.
- **mmh3 hash**: Standardized hash of favicon bits; identical favicons have same hash.
- **Use case**: Find candidate clusters, then inspect the icon and deployment context. Common templates, copied assets and hash collisions prevent a favicon match alone from establishing an operator.
- **Tools**: Shodan/Censys can filter by favicon hash.

### Page Fingerprinting

- **URLScan.io** (urlscan.io): On-demand webpage scan. Input URL → screenshot + resource map (scripts, images, domains loaded).
- **Visual similarity**: Multiple URLs with same page structure may be related infrastructure.

---

## SSL/TLS Certificate Analysis

### Certificate Reuse Pivots

- **Certificate identity**: Retain the SHA-256 fingerprint, issuer, serial, SANs, validity and observation source/time. Issuer plus serial identifies a certificate within that issuer's namespace, not its operator.
- **Certificate reuse**: Equal fingerprints indicate the same certificate artifact. Shared TLS termination, copied default certificates and reused deployments are alternatives to common ownership; compare the hosts' dated service evidence.
- **Public-key reuse**: Compare SubjectPublicKeyInfo across certificates. Repeated key material is a pivot, not proof of the same administrator or of who currently holds the private key.
- **Issuer**: A shared public CA is common infrastructure, not an attribution signal. See [RFC 5280 certificate fields](https://www.rfc-editor.org/rfc/rfc5280.html#section-4.1.2).

### Wildcard Certificates

- **`*.example.com`**: For TLS service-name matching, covers one label such as `api.example.com`, not `example.com` or `a.b.example.com`. Other SAN entries may cover those names separately. See [RFC 9525 section 6.3](https://www.rfc-editor.org/rfc/rfc9525.html#section-6.3).
- A wildcard does not enumerate existing hosts or establish centralized operation. Discover and observe each candidate separately.

### Subject Identity and Self-Signed Certificates

- Matching issuer and subject distinguished names identifies a **self-issued** certificate. Calling it **self-signed** also requires its signature to verify with the embedded public key; name equality alone is insufficient. See [RFC 5280 sections 3.2 and 4.1.2.4](https://www.rfc-editor.org/rfc/rfc5280.html#section-3.2).
- A self-asserted subject `O`, product name or placeholder such as `Internet Widgits Pty Ltd` is not operator identity. A copied device certificate is at most a product-family lead; confirm the product from other observations before naming it.
- CA-validated OV/EV subject identity has different provenance from self-asserted device strings. Inspect the chain, validation policy and relevant dates before using the organization field, and link it to the legal entity. DV validates domain control without organization identity; even validated subscriber identity alone does not establish who runs a particular host today. See [CA/Browser Forum certificate profiles](https://cabforum.org/working-groups/server/baseline-requirements/requirements/#71271-subscriber-certificate-types).

---

## DNS Enumeration

### Zone Transfers

- **DNS AXFR**: A direct request to an authoritative server is active reconnaissance; use the [active-recon workflow](../../recon-technique/references/active-recon.md) when this is part of the task scope. A denied transfer does not establish an empty zone.
- **Tools**: `dig axfr @ns.example.com example.com`, `nslookup`, `zonetransfer.me`.

### Subdomain Enumeration (Online)

- **Passive discovery**: [Subfinder](https://docs.projectdiscovery.io/opensource/subfinder/overview) queries passive sources; it is not a DNS wordlist brute-forcer. Record source coverage and failures.
- **DNS brute force/resolution**: Choose and verify the specific tool mode in [active recon](../../recon-technique/references/active-recon.md); a tool's name alone does not establish passive behavior.
- **Zone file leaks**: Occasionally zone files are publicly exposed (GitHub, pastebin).

### MX / SPF / TXT Records

- **MX records**: Configured mail exchanger addresses.
- **SPF records**: Published sender-authorization policy; evaluate mechanisms before attributing a provider.
- **TXT records**: May contain DKIM keys, challenge tokens or other service configuration.
- Separate configured, observed-active and vendor-verified states with [DNS vendor interpretation](dns-vendor-fingerprints.md).

---

## Hosting Provider & CDN Mapping

### Hosting Detection

- **IP geolocation**: Record the database estimate and date; it does not establish a data center or origin location.
- **AS Organization**: Network-level attribution, distinct from the host's tenant/operator.
- **Reverse DNS**: Often reveals hosting provider pattern (e.g., `*.example-hosting.com`).

### CDN Indicators

- Compare the CNAME chain, service observations and provider-published product ranges using [edge-fronted host analysis](dns-vendor-fingerprints.md#edge-fronted-hosts).
- Short TTLs, a common certificate issuer or frequent certificate renewal do not distinguish a CDN/WAF from ordinary automated hosting. Preserve them as observations without assigning a product.

---

## Asset-to-Organization Attribution

Label each proposed relationship before adding it to the map. Use the [claim and evidence contract](recon-operations-playbook.md#claim-and-evidence-contract); record the subject, relation, object and time interval, not a generic "belongs to" score.

| Relation | Evidence to seek | Do not substitute |
|---|---|---|
| `owns` | Registration/assignment evidence or an authoritative asset statement tied to the exact legal entity and relevant date | Brand resemblance, provider overlap or a registrant privacy proxy |
| `operates` | Target-specific administrative/service evidence identifying who runs the host; corroborate with the identified operator's documentation or another independent provenance | Ownership of the IP block, a shared certificate or a default device subject |
| `uses_service` | The target's observed service behavior or configuration connected to the provider, with configured/active status explicit | Ownership of the provider, network or other tenants |

- **Check who can create each signal.** A candidate-domain controller can publish both an SPF include and a CNAME pointing toward the target without the target owning that domain. SPF expressly supports independent administrative domains; SaaS customers publish CNAMEs to their provider. See [RFC 7208 section 5.2](https://www.rfc-editor.org/rfc/rfc7208.html#section-5.2) and [Cloudflare's customer-CNAME model](https://developers.cloudflare.com/cloudflare-for-platforms/cloudflare-for-saas/start/advanced-settings/apex-proxying/).
- **Trace independent provenance, not record kinds.** Two search engines repeating one certificate or two records from one controlled zone are not two independent ownership sources. Shared hosting, managed service, partner integration, copied certificate and stale migration are competing explanations; a small SAN list or dedicated-looking address does not remove them.
- **Choose a discriminating check.** For a domain pointing at the target, seek an asset statement from the target's independently established site or a dated operator record identifying the exact domain and entity. If a partner relationship is claimed, verify whether that explains the routing without ownership. Inspect the returned evidence; merely running a lookup cannot resolve the claim.
- **Keep negative findings bounded.** No result in CT, WHOIS, DNS or a search index means no evidence in that source/time/query, not "unrelated". Exclude a candidate only when the observed contradiction actually rules out the stated relationship for the relevant interval; otherwise leave it unresolved.
- Keep lookalikes and partners as separate subjects until a supported relationship links them: see [ct-phishing-and-attribution.md](ct-phishing-and-attribution.md).

---

## Threat Actor Infrastructure Pivots

### C2 Infrastructure

- **Known C2 domain** → crt.sh (find subdomains, other infrastructure).
- **Known C2 IP** → Shodan/Censys (find other services on same IP).
- **Shared registrants** → WHOIS registrant name/email (find other domains under same registrant).
- **Nameserver reuse** → If threat actor uses custom NS for one domain, find other domains using same NS.
- **SSL certificate reuse** → Same artifact is a candidate linkage; apply the [certificate reuse limits](#certificate-reuse-pivots) before attributing an operator.

### Attribution via Infrastructure

- **Hosting provider choices**: Certain hosting providers favor certain threat actors (e.g., bulletproof hosts for ransomware).
- **Nameserver patterns**: Threat actors often reuse custom nameservers across multiple campaigns.
- **WHOIS contact info**: Sometimes registrant email/phone reveals other domains.

---

## Workflow: Domain to Infrastructure Map

1. **Start with domain** (e.g., `example.com`).
2. **Certificate Transparency** (crt.sh): Find candidate names in indexed certificates/precertificates.
3. **Passive DNS** (SecurityTrails): Historical IPs for main domain + each subdomain.
4. **Resolve current**: `nslookup example.com` → get current IP.
5. **Shodan/Censys**: Search each IP → ports, services, versions.
6. **Reverse IP**: Retrieve candidate co-hosted names within the provider's dated observations.
7. **ASN lookup**: Find IP → observed origin ASN; distinguish provider-wide space from target-linked assets.
8. **WHOIS/RDAP**: Record allocation/registration holders separately from the service operator and physical location.
9. **Favicon hash**: Look for identical favicons across infrastructure.
10. **Archive**: Screenshots via archive.today, timestamps, WARC snapshots.
11. **Synthesis**: Network diagram with dated `owns`, `operates` and `uses_service` edges; retain unresolved candidates separately from supported relationships.

---

## Anti-Patterns

- **Assuming single IP = single operator**: Shared hosting hosts 1000s of domains on one IP. Require additional pivots.
- **Ignoring CNAME aliases**: Reverse DNS may show CDN or provider, not the actual target.
- **Over-relying on reverse DNS**: Can be spoofed; confirm with active checks only when direct contact is part of the engagement.
- **Missing historical data**: Last week's IP matters; check PDNS history before concluding.
