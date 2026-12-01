# Company & Organization Research

Company OSINT reveals organizational structure, financial health, employee data, infrastructure, risk exposure—purely from public records and online sources.

## Research Objectives

- **Profile verification**: Legal entity status, location, leadership, financials.
- **Workforce**: Employees, roles, employment history, skills.
- **Supplier/Customer links**: Business relationships, partnerships.
- **Leaked documents**: Emails, contracts, internal plans (dark web, breach databases).
- **Risk assessment**: Regulatory violations, bankruptcies, litigations, M&A activity.
- **Infrastructure footprint**: Domains, subsidiaries, offices, acquisitions.

---

## Business Registries

Most countries maintain public registries of registered companies.

### Global & Multi-Region

- **OpenCorporates** (opencorporates.com): World's largest open company database; 175M+ companies searchable. Input company name → returns registered details (address, officers, registration date, status).
- **Wikipedia**: Often has company founding details, history, leadership.
- **Crunchbase** (web, limited free): Startup/tech company profiles, funding rounds, people, locations.
- **Open Ownership datasets** (bods-data.openownership.org): downloadable public beneficial-ownership datasets in BODS format; the Register search UI closed on 2024-11-29. Record the dataset date and jurisdiction before citing an ownership claim.

### Legal entities and relationships: GLEIF and Wikidata

Resolve the legal entity before mapping its infrastructure: verify the LEI against its record, or match registration authority, jurisdiction and company number. A matching name, country, group website or Wikidata item alone does not establish identity; retain unresolved candidates separately.

- **GLEIF lookup** (no key): `https://api.gleif.org/api/v1/lei-records?filter[entity.legalName]=<legal name>` returns candidates, not an exact-name match; `filter[fulltext]=<words>` broadens discovery. Check `attributes.entity`: `legalName.name`, `jurisdiction`, `registeredAt`, `registeredAs`, `status` and `successorEntities[*]`. The [plural successor field](https://www.gleif.org/content/4_lei-data/1_access-and-use-lei-data/6_supporting-documents/GLEIF-API-Changes-Documentation.html) preserves all successors; the deprecated singular field exposes only the first.
- **Relationship meaning:** follow the returned `direct-parent`, `ultimate-parent`, `direct-children` and `ultimate-children` links, including their `relationship-record` / `relationship-records` links. These parent/child relations describe [accounting consolidation](https://www.gleif.org/en/lei-data/access-and-use-lei-data/level-2-data-who-owns-whom), not beneficial ownership. Preserve the reported relationship type and direction. Where a `reporting-exception` link appears, read its category, reason and reference: `NO_LEI`, `NON_CONSOLIDATING`, `NATURAL_PERSONS` and `NON_PUBLIC` describe different gaps; [an exception](https://www.gleif.org/en/lei-data/access-and-use-lei-data/level-2-data-reporting-exceptions-2-1-format) alone does not establish the absence of an owner.
- **Freshness and coverage:** retain the source URL and retrieval date; for both entity and relationship records inspect `attributes.registration.status`, `lastUpdateDate`, `nextRenewalDate` and `corroborationLevel`. Also inspect relationship status and `relationship.periods` by period type. LEI registration status is separate from entity status. Follow pagination links, set a traversal cap, and state omitted pages/branches; missing results do not prove the absence of subsidiaries.
- **Wikidata discovery:** `https://www.wikidata.org/w/api.php?action=wbsearchentities&search=<name>&language=en&format=json`. Useful claims: website `P856`, LEI `P1278`, country `P17`, parent organization or unit `P749`, child organization or unit `P355`, owned by `P127`, owner of `P1830`. Retrieve the selected item's statements with `action=wbgetentities&ids=<QID>&props=claims&format=json` on the same endpoint. Inspect each relevant statement's [references](https://www.wikidata.org/wiki/Help:Sources) and [time qualifiers](https://www.wikidata.org/wiki/Help:Qualifiers) (`P580` start, `P582` end, `P585` point in time), then read its cited source. An item-wide citation or retrieval date does not make every claim current; absent qualifiers do not establish current ownership.

For each proposed edge, retain the observed record, the precise relationship it supports and its source date. If consolidation is observed but ownership is the question, check a dated shareholding disclosure or registry filing; if identity remains ambiguous, check the registration number before expanding the graph.

### US

- **SEC EDGAR** (sec.gov/edgar): US public company filings (10-K, 10-Q, 8-K, proxy statements). Rich financial + governance data.
- Beneficial ownership: no public register (FinCEN BOI is not released). Use state filings, OpenCorporates officers, and the beneficial-ownership tables of public companies' proxy statements (DEF 14A).

### EU

- **EU Tenders** (ted.europa.eu): EU procurement notices; reveals company contracts.

### Russia

- **Rusprofile** (rusprofile.ru): Russian company data.
- **Kontur.Focus** (focus.kontur.ru): Freemium Russian business data.
- **EGRUL/EGRIP**: Official Russian registry (captcha-gated).
- **zakupki.gov.ru**: Government procurement; reveals government contracts.

### China

- **GSXT** (gsxt.gov.cn): National Enterprise Credit Info System.
- **Qichacha** (qcc.com) / **Tianyancha** (tianyancha.com): Freemium Chinese company data.
- **MIIT Beian** (beian.miit.gov.cn): ICP filings; links domains to legal entities via Unified Social Credit Code (USCC).

---

## Employee & Recruitment Intel

### LinkedIn

- **Company page**: All employees, past employees, roles, seniority.
- **Keyword search**: `(job title) at (company)` returns people profiles.
- **Endorsements & Skills**: Reveals technical focus areas.
- **Timeline**: Job postings show openings + hiring focus.

### Job Boards

- **Indeed, LinkedIn Jobs, Glassdoor**: Reveals hiring, salaries, required skills.
- **Tech stacks**: Job descriptions mention programming languages, frameworks, tools → inference of infrastructure.
- **Salary data**: Glassdoor, Levels.fyi reveal compensation by role.
- **hh.ru** (Russia): Russian job postings with office locations, required certifications.

### GitHub

- **Company employees**: Search `org:companyname` to find repos maintained by company.
- **Commits**: Author names, email domains (company emails).
- **Technology choices**: Repos reveal tech stack, dependencies, coding practices.
- **Hiring signals**: Many new open-source projects can indicate growth.

### Glassdoor

- **Reviews**: Former employee insights on culture, pay, turnover.
- **Salaries**: Crowdsourced compensation data by role + level.
- **Interview reports**: Questions asked, company processes.

---

## Leaked Documents & Breaches

Companies suffer data breaches, insider leaks, email compromises.

### Dark Web & Leak Indices

- **OCCRP Aleph** (aleph.occrp.org): Investigative documents, leaks, company records.
- **Distributed Denial of Secrets** (ddosecrets.com): Leaked datasets (Conti, LockBit ransomware leaks, etc.).
- **Have I Been Pwned** (haveibeenpwned.com): Corporate email addresses exposed in breaches.
- **Dehashed** (dehashed.com): Company credential leaks.
- **IntelX** (intelx.io): Dark web index; company email leaks, source code.

### Search Strategies

- Email domain → breach lookups (how many employees' credentials leaked?).
- Company name + "leaked" → dark web indices.
- Ransom leak sites (Conti, LockBit, etc.) sometimes publish company names + samples.

---

## Financial & Compliance Filings

### Public Companies

- **SEC EDGAR**: 10-K (annual), 10-Q (quarterly), 8-K (material events), proxy statements.
- **CIK lookup**: SEC Central Index Key; use to search one company across all filings.

### Regulatory Records

- **Patent databases** (USPTO, WIPO, Google Patents): Reveals R&D focus, technology direction.
- **Trademark filings**: Brand portfolio, product/service names.
- **Regulatory violations**: FTC, CFPB, state Attorney General enforcement actions often public.

### Litigation

- **PACER** (pacer.uscourts.gov): US federal court records; search company lawsuits.
- **State court systems**: Vary by state; some searchable online.
- **Legal intelligence platforms** (LexisNexis, Thomson Reuters): Paid alternatives.

---

## Domain & Web Presence

### Domain Registration

- **WHOIS lookup**: Registrant info (often redacted), registrar, creation date, nameservers.
- **WHOIS history**: SecurityTrails → historical ownership.
- **Nameserver analysis**: Who hosts the company's DNS? Shared servers might reveal other domains under same operator.

### Acquisition & Portfolio Mapping

- **BuiltWith** (builtwith.com): Reverse tech-stack lookup. Input company domain → returns all technologies used (analytics, CMS, CDN, etc.).
- **Certificate Transparency logs** (crt.sh): All subdomains + certificates issued for a domain.
- **Passive DNS** (SecurityTrails, DNSDB, Rapid7 data): Historical A/AAAA/CNAME records → reveals IP ownership, provider changes, service migrations.

### Subsidiary / Acquisition Discovery

- SEC filings → merger/acquisition history.
- Domain registrant searches → find domains under same owner/registrant email.
- Trademark portfolio → product/brand acquisitions.

---

## Financial Intelligence

### Stock & Investor Data

- **FinViz** (finviz.com): Stock charts, insider trading, news.
- **Seeking Alpha**: Analyst commentary, insider trades.
- **Insider Trades** (official SEC Form 4): Track executive stock sales/purchases (timing reveals confidence/concern).

### Funding & VC

- **Crunchbase**: Funding rounds, investors, exits.
- **PitchBook** (paid): Comprehensive VC/PE intelligence.

### Bankruptcy & Litigation

- **PACER**: Federal court filings; bankruptcies are searchable.
- **BRB Publications**: Bankruptcy databases.

---

## Tech & Infrastructure Footprint

### Technology Stack Detection

- **BuiltWith**: Analytics tags, CMS, hosting provider, payment processors → business model clues.
- **Wappalyzer** (browser extension): Similar tech detection.
- **HTTPStatus codes & redirects**: Man-in-the-middle via network capture.

### IP & Hosting

- **ASN lookups**: Company domain → IP → ASN (Autonomous System Number). BGP Toolkit reveals other IPs under same ASN.
- **Shodan (filtered)**: Internet-connected services indexed by IP/port. Can reveal misconfigured services, versions, banners.
- **Censys**: Certificate enumeration, host discovery.

### Cloud Footprint

- AWS/Azure/GCP buckets may be publicly exposed. Tools like:
  - **S3 bucket enumeration**: Try common patterns (company-name, company-name-backups, etc.) on AWS.
  - **Azure Blob Storage**: Similar enumeration.

---

## Relationship Mapping

### Supply Chain & Partnerships

- **SEC filings**: Material suppliers, partners, customers (in risk disclosures).
- **Press releases**: Partnerships, contracts, joint ventures.
- **LinkedIn**: Company → employees with listed experience at suppliers/partners.
- **B2B databases**: ZoomInfo, Apollo → business relationships.

### Investor Relationships

- **Investor registries**: Shareholding lists (public companies).
- **Board interlocks**: Officers serving on multiple company boards (suggests networks).

---

## Compliance & Regulatory Status

### OFAC & Sanctions

- **OFAC SDN List** (sanctionssearch.ofac.treas.gov): US Office of Foreign Assets Control; check if company/officers are sanctioned.
- **EU Sanctions Map** (sanctionsmap.eu): EU sanctions list.
- **OpenSanctions** (opensanctions.org): Aggregated persons/entities datasets.

### Business Licenses & Registrations

- **State Secretary offices**: Many states allow online business entity searches.
- **Professional licenses**: If company employs licensed professionals (accountants, lawyers, doctors), check state licensing boards.

### Anti-Corruption & AML

- **World Bank Sanctions**: Check if company has been flagged.
- **FATF Mutual Evaluation Reports**: Country-level compliance assessments.

---

## Workflow: Company Profile

1. **Initiate**: Company name + country → OpenCorporates.
2. **Registry search**: Pull legal entity details, officers, creation date.
3. **Financials**: SEC EDGAR (US) or equivalent registry.
4. **Workforce**: LinkedIn company page, job boards, GitHub.
5. **Breach exposure**: Email domain → Have I Been Pwned, Dehashed.
6. **Domain intel**: WHOIS, Certificate Transparency, BuiltWith, domain history.
7. **Relationships**: Suppliers, partners, investors (SEC filings, press releases).
8. **Regulatory**: OFAC, sanctions, litigation (PACER).
9. **Synthesis**: Org chart (officers, key employees), financial health, risk profile, infrastructure footprint.
10. **Archive**: Everything via archive.today or screenshots; document sources.

---

## Non-EN registries — CN, RU

English-language registries miss most CN/RU corporate intel. Use native portals + machine translation.

### China

- **USCC (Unified Social Credit Code):** 18-character identifier. Structure: `[registering-authority:1][category:1][admin-division:6][org-code:9][checksum:1]`. Knowing the USCC unlocks every CN registry.
- **Tianyancha** (https://www.tianyancha.com) — most complete free CN company DB; officers, beneficial owners, litigation, branches. Login often required for deep fields.
- **Qichacha** (https://www.qcc.com) — peer alternative; sometimes has fields Tianyancha redacts.
- **GSXT (National Enterprise Credit Info Publicity System):** https://www.gsxt.gov.cn — authoritative gov registry; basic registration data.
- **ICP Beian** (https://beian.miit.gov.cn) — every CN-hosted website must register ICP license; lookup ties domain ↔ legal-entity name ↔ admin contact.
- **GSXT annual reports (企业年报)**: yearly per-company filings in GSXT — shareholders and capital contributions, foreign investments, equity changes, headcount.

**Workflow:** company name → Tianyancha (USCC + officers) → GSXT (validate) → ICP Beian (all owned domains) → enumerate adjacent subsidiaries → pivot officers to LinkedIn for cross-border identity.

### Russia

- **Rusprofile** (https://www.rusprofile.ru) — company by INN/OGRN; financials, contracts, litigation.
- **ZA-CHESTNYIBIZNES** (https://zachestnyibiznes.ru) — alt source; deep officer history.
- **FNS / EGRUL** (https://egrul.nalog.ru) — gov registry; download official PDF extract by INN.
- **Контур.Фокус** (Kontur Focus) — paid but comprehensive; trial available.
- **Arbitr.ru** (https://kad.arbitr.ru) — commercial litigation records.

**Workflow:** name/INN → Rusprofile → FNS extract for legal proof → Arbitr for disputes (reveals counterparties + grievances) → officer pivot.

### OpenCorporates power-use

- API: https://api.opencorporates.com/v0.4/companies/search — JSON; needs an API token (anonymous calls return 401).
- `?q={name}&jurisdiction_code=us_de` — Delaware shell-company lookup.
- Cross-jurisdiction officer search: https://opencorporates.com/officers — same person across multiple jurisdictions exposes corporate networks.
