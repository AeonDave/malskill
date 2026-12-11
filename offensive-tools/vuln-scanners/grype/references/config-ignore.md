# grype — Config, Ignore Rules & Integrations

## .grype.yaml Reference

Run `grype config locations` for the search order on the host. Inspect the resolved settings with `grype -c .grype.yaml config --load`.

```yaml
# .grype.yaml

# Ignore specific vulnerabilities
ignore:
  - vulnerability: CVE-2021-12345
    fix-state: unknown
    reason: "Not exploitable in our config"
    package:
      name: libcurl
      version: 7.1.5
      type: deb
      location: /usr/lib/x86_64-linux-gnu/libcurl.so.4

  # Ignore entire fix-state category
  - fix-state: wont-fix

# Fail build threshold
fail-on-severity: high

# Include findings regardless of fix availability
only-fixed: false

# Layer scope
search:
  scope: squashed

# Output
output: [table]

# Database
db:
  auto-update: true
  validate-age: true
  max-allowed-built-age: 120h  # 120 hours before considered stale

# Registry authentication
registry:
  insecure-skip-tls-verify: false
  auth:
    - authority: docker.io
      username: myuser
      password: mypassword
    - authority: registry.company.com
      token: my_token
  ca-cert: /path/to/ca.crt

# Logging
log:
  level: warn   # error, warn, info, debug, trace
  quiet: false
```

## Ignore Rule Fields

| Field | Values |
|-------|--------|
| `vulnerability` | Vulnerability ID. Use `include-aliases: true` to match related IDs as well |
| `fix-state` | `wont-fix` / `unknown` / `fixed` / `not-fixed` |
| `package.name` | Package name |
| `package.version` | Specific version |
| `package.type` | `deb`, `rpm`, `npm`, `python`, `go-module`, etc. |
| `package.location` | File path glob |
| `reason` | Free text (metadata only) |

Use the fields listed by the installed version's `grype config`. An unsupported condition on a rule can leave a broader suppression than intended. Inspect `ignoredMatches` in the JSON report and check the package and reason. [Anchore filtering](https://oss.anchore.com/docs/guides/vulnerability/filter-results/)

## VEX Integration

VEX (Vulnerability Exploitability eXchange) documents filter results based on actual exploitability:

```bash
# Apply VEX document
grype myapp:latest --vex vex.json

# VEX status values:
# not_affected   - publisher states that the specified product is unaffected
# affected       - publisher identifies the specified product as affected
# fixed          - the referenced product version contains a fix
# under_investigation - still analyzing
```

## syft + grype SBOM Workflow

```bash
# Generate SBOM with syft, scan with grype
syft nginx:latest -o json | grype --output json

# Generate SPDX SBOM, then scan
syft myapp:latest -o spdx-json --file sbom.spdx.json
grype sbom:sbom.spdx.json

# CycloneDX
syft myapp:latest -o cyclonedx-json --file sbom.cdx.json
grype sbom:sbom.cdx.json -f high

# Install syft
brew install anchore/syft/syft
# or: curl -sSfL https://raw.githubusercontent.com/anchore/syft/main/install.sh | sh
```

## GitHub Actions

```yaml
name: Container Vulnerability Scan
on: [push, pull_request]
jobs:
  grype:
    runs-on: ubuntu-latest
    permissions:
      contents: read
      security-events: write
    steps:
      - uses: actions/checkout@v4
      - name: Build image
        run: docker build -t myapp:${{ github.sha }} .
      - name: Run Grype scan
        id: scan
        uses: anchore/scan-action@v7
        with:
          image: myapp:${{ github.sha }}
          fail-build: true
          severity-cutoff: high
          output-format: sarif
      - name: Upload SARIF
        if: ${{ !cancelled() && steps.scan.outputs.sarif != '' }}
        uses: github/codeql-action/upload-sarif@v4
        with:
          sarif_file: ${{ steps.scan.outputs.sarif }}
```

The scan action exposes the generated report path as a step output. Publishing SARIF also requires code scanning to be available for the repository. [Anchore scan-action outputs](https://github.com/anchore/scan-action#action-outputs)
