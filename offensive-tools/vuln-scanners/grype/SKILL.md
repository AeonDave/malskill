---
name: grype
description: "Fast vulnerability scanner for container images, filesystems, SBOMs, and directories."
license: Apache-2.0
compatibility: "Linux / macOS / Windows."
metadata:
  author: AeonDave
  version: "1.1"
---

# grype

Fast vulnerability scanner with composite risk scoring — CVEs in images, code, SBOMs.

## Quick Start

```bash
# Scan Docker image
grype nginx:latest

# Scan directory
grype dir:/path/to/project

# Scan SBOM file
grype sbom:sbom.json

# Show fixable findings and fail on High or Critical
grype nginx:latest --only-fixed -f high
```

## Scan Targets

```bash
grype <image>                    # Docker/OCI image (pulls from registry)
grype dir:<path>                 # Local filesystem/directory
grype sbom:<file>                # SBOM file (SPDX or CycloneDX)
grype docker-archive:<file>      # Saved Docker archive (.tar)
grype registry:<image>           # Force registry source
```

## Core Flags

| Flag | Purpose |
|------|---------|
| `-o, --output <fmt>` | Output format: `table` / `json` / `sarif` / `cyclonedx` / `template` |
| `--file <path>` | Write output to file |
| `-f, --fail-on <sev>` | Exit 2 if severity ≥ level: `critical/high/medium/low/negligible` |
| `--only-fixed` | Show only vulns with available fix |
| `--only-notfixed` | Show only unfixed vulns |
| `--ignore-states <states>` | Comma-separated fix states from `wont-fix`, `unknown`, `fixed`, `not-fixed` |
| `-s, --scope <scope>` | Layer scope: `squashed` (default) / `all-layers` / `deep-squashed` |
| `--sort-by <key>` | Sort: `severity` / `epss` / `risk` / `kev` / `package` |
| `--add-cpes-if-none` | Generate CPEs for packages missing them |
| `--by-cve` | Prefer a CVE identifier when the data source supplies one |
| `--platform <os/arch>` | Platform for multi-arch images (`linux/amd64`) |
| `--distro <dist:ver>` | Override distro detection |
| `--vex <file>` | Apply VEX document for result filtering |
| `--show-suppressed` | Include suppressed findings in table output. JSON records them in `ignoredMatches` |
| `-q, --quiet` | Suppress logs |
| `-v` / `-vv` | Verbose / debug |
| `-c, --config <file>` | Config file path |

## Database Management

```bash
grype db status          # Show current DB metadata
grype db check           # Check for updates
grype db update          # Download latest DB
grype db list            # Available databases
grype db search --vuln CVE-2021-44228
grype db search --pkg curl
```

## Risk Scoring

Grype reports risk on a **0–100** scale. Use it to prioritize findings. The EPSS probability and its percentile rank are separate values. KEV marks observed exploitation. [Anchore result interpretation](https://oss.anchore.com/docs/guides/vulnerability/interpreting-results/)

```bash
# Sort by risk score (highest = most actionable)
grype nginx:latest --sort-by risk

# Sort by EPSS (exploitation likelihood)
grype nginx:latest --sort-by epss

# Sort by KEV status first
grype nginx:latest --sort-by kev
```

## Common Workflows

```bash
# CI gate for High or Critical findings with an available fix
grype myapp:latest --only-fixed -f high
echo $?   # 0 = threshold not met after filtering, 2 = threshold met

# JSON report with all details
grype nginx:latest -o json --file vuln_report.json

# SARIF for GitHub Advanced Security
grype myapp:latest -o sarif --file grype.sarif

# Scan with ignore rules
grype myapp:latest -c .grype.yaml

# Scan all image layers (not just squashed)
grype myapp:latest --scope all-layers

# Scan SBOM from syft
syft nginx:latest -o json | grype --output json

# Explain a specific CVE
grype explain --id CVE-2021-44228 < vuln_report.json

# Check if image has any KEV-listed vulns
grype myapp:latest --sort-by kev -o table
```

## Output Parsing

```bash
grype nginx:latest -o json --file scan.json

# Extract findings
cat scan.json | jq '.matches[] | {cve: .vulnerability.id, pkg: .artifact.name, severity: .vulnerability.severity, fix: .vulnerability.fix.versions[0]}'

# Count by severity
cat scan.json | jq '[.matches[].vulnerability.severity] | group_by(.) | map({sev: .[0], count: length})'

# Only CRITICAL with fixes
cat scan.json | jq '.matches[] | select(.vulnerability.severity=="Critical" and (.vulnerability.fix.versions | length > 0)) | {cve: .vulnerability.id, pkg: .artifact.name, fix: .vulnerability.fix.versions[0]}'
```

## Resources

| File | When to load |
|------|--------------|
| [Configuration and ignore rules](references/config-ignore.md) | Load when configuring a CI gate, VEX filtering, registry access or SBOM input |
