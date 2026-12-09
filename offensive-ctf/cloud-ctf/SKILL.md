---
name: cloud-ctf
description: "Cloud security challenges; AWS/GCP/Azure creds, buckets, IAM, metadata, KMS/secrets, snapshots, object versions, identity chains."
license: MIT
compatibility: "AgentSkills-compatible agents; aws-cli, gcloud, gsutil required."
metadata:
  author: AeonDave
  version: "1.4"
---
# Cloud CTF

Goal: solve cloud security CTF tasks by enumerating from a known entry point, confirming identity and permissions at every hop, and following the shortest validated path to the objective.

## When this skill applies

- Leaked AWS access key / secret key pair in a challenge description.
- AWS ARN unique ID (AROA, AIDA, ASIA, AKIA prefix) to resolve.
- GCP service account JSON key file provided.
- Azure credentials, tenant/subscription context, managed-identity shell, storage URL, SAS token, or Key Vault clue provided.
- SSH access to a cloud VM instance.
- Challenge involves S3/GCS/Blob buckets, IAM roles, KMS keys, EC2 snapshots, Firestore, WorkDocs, Secret Manager, or cloud metadata.

## Quality gates

- Confirm identity before every service call.
- Run `list-object-versions` / `gsutil ls -a` before concluding a bucket is empty.
- Run `enumerate-iam` on every new credential set.
- Check with `file` whether a KMS blob is base64 text or raw binary before decrypting.
- Use Mimikatz or `impacket-secretsdump LOCAL` (not samdump2) for Windows 10 1607+ / Server 2016+ SAM hashes.
- Record the pivot graph: identity → permission → service → output → next identity.

## Anti-patterns

- Skipping `list-object-versions` on S3/GCS buckets.
- Using samdump2 on Windows 10 1607+ / Server 2016+ SAM → blank hashes (AES-encrypted; use Mimikatz or impacket-secretsdump).
- Using IMDS credentials from your local machine → GuardDuty alert.
- Cracking bcrypt hashes before trying password reuse from recovered secrets.
- Treating `AccessDenied` as dead-end — try versioned objects, different key IDs, or other services.

## Resource routing

- AWS unique ID (entry B: `AROA`/`AIDA`/... to resolve to an ARN): read the "Unique ID resolution (AWS)" section of [references/iam-escalation-and-ssrf-chains.md](references/iam-escalation-and-ssrf-chains.md) for the prefix table and the trust-policy trick.
- AWS service exploitation after Phase 1 — S3 versions, Secrets Manager, KMS decryption, EC2 snapshot forensics (dsnap, guestfish, VHDX, SAM extraction, pass-the-hash), IMDS from inside EC2, DS/WorkDocs, SSM, Cognito Identity Pools, DynamoDB, SQS, ECS task definitions, API Gateway keys, CloudTrail: load [references/aws-service-cheatsheet.md](references/aws-service-cheatsheet.md) and use the section for each service enumeration found.
- GCP service exploitation — gsutil versions, metadata service and `compute.instances.setMetadata` SSH-key injection, Secret Manager versions, Firestore dump, TOTP from a recovered seed, Cloud Functions, GKE: load [references/gcp-service-cheatsheet.md](references/gcp-service-cheatsheet.md).
- Azure credentials, tenant/subscription context, managed-identity shell, storage URL, SAS token, or Key Vault clue: load [references/azure-service-cheatsheet.md](references/azure-service-cheatsheet.md) for the CTF priority list and command details.
- Low-privilege identity or SSRF that must be chained — AWS IAM escalation actions, SSRF → IMDS with blocklist bypasses, S3/Secrets/Lambda/GCP/Azure pivots, CodeBuild privileged container escape (BASH_FUNC entrypoint bypass, `core_pattern` host escape), LocalStack/floci, SQS worker YAML deserialization, CI/CD OIDC federation, EKS/GKE pod identity: load [references/iam-escalation-and-ssrf-chains.md](references/iam-escalation-and-ssrf-chains.md).

### Technique integration

Load for deep methodology:
- `cloud-security-technique` — full enumeration workflows, IAM paths, detection-aware pivoting.
- `container-technique` — container escape vectors including core_pattern, cgroups, Docker socket.

### Tool routing

- `aws-cli` for AWS identity, IAM, S3, KMS, Secrets Manager, EC2, DS, WorkDocs, and IMDS-assisted pivots.
- `gcloud-cli` for GCP IAM, Storage, Compute metadata, Secret Manager, Firestore, Functions, and GKE pivots.
- Azure CLI (`az`) for Azure account context, RBAC, Storage, Key Vault, and managed identity pivots.
- `pacu` when an AWS task needs broader permission mapping.
- `gitleaks` and `trufflehog` when cloud credentials or service-account keys may be hidden in repositories or archives.
- `john`, `hashcat`, and TOTP tooling only after recovered secrets and password reuse have been tested.

## Operating model

```
Entry point classification:
  A. AWS access key (AKIA.../ASIA...) → enumerate-iam → map services → pivot
  B. AWS unique ID (AROA/AIDA prefix) → resolve via IAM trust policy trick
  C. GCP service account key JSON → gcloud auth → enumerate roles → pivot
  D. Shell on cloud VM → IMDS metadata → credentials → enumerate
  E. Leaked URL / bucket name → anonymous access → authenticated list → versions
  F. Azure account/SAS/managed identity → az account show → role/scope/storage/key vault pivot

Loop:
  1. Identify and classify the entry point.
  2. Enumerate permissions with the smallest blast radius first.
  3. Map services accessible with current credentials.
  4. Pivot: recover deleted objects, assume roles, steal IMDS credentials.
  5. Repeat with each new credential set until the objective is reached.

Validation signal: flag value, decrypted file content, or secret value.
```

Do not brute-force services blindly — always start with identity confirmation and permission enumeration.

---

## Phase 0 — Entry point classification

AWS unique ID (`AROA`/`AIDA` prefix): resolve with the trust-policy trick in [references/iam-escalation-and-ssrf-chains.md](references/iam-escalation-and-ssrf-chains.md).

### AWS access key setup

```bash
aws configure
# Enter: access key, secret key, region (usually us-east-1), format (json)

# Always confirm identity first
aws sts get-caller-identity
```

### GCP service account key setup

```bash
gcloud auth activate-service-account --key-file=serviceaccount.json
gcloud config set project <project-id>
```

### Azure context setup

```bash
az account show
az account list --output table
az account set --subscription <subscription-id>
az role assignment list --assignee <object-id> --all
```

---

## Phase 1 — Permission enumeration

### AWS: enumerate-iam (blind permission discovery)

```bash
git clone https://github.com/andresriancho/enumerate-iam
python3 enumerate-iam.py --access-key AKIA... --secret-key <secret>
# For temporary credentials (ASIA):
python3 enumerate-iam.py --access-key ASIA... --secret-key <secret> --session-token <token>
```

Focus on `[INFO]` lines with `worked!`. High-value discoveries to act on immediately:

| Discovery | Next action |
|-----------|-------------|
| `s3.list_buckets` | List buckets, then check versioning |
| `ds.describe_directories` | Directory Service → WorkDocs |
| `ec2.describe_snapshots` | Snapshot forensics |
| `ec2.describe_instances` | Running VMs, instance profiles |
| `kms.list_keys` | KMS decryption |
| `secretsmanager.list_secrets` | Direct credential access |
| `cognito-identity.list_identity_pools` | Unauthenticated AWS credentials |
| `dynamodb.list_tables` | DynamoDB data enumeration |
| `sqs.list_queues` | Message queue access |
| `ecs.list_clusters` | Container task/credential access |
| `apigateway.get_rest_apis` | API discovery and API key extraction |
| `cloudtrail.describe_trails` | Activity log access |

### GCP: enumerate roles and permissions

```bash
# Try IAM policy (often denied, worth attempting)
gcloud projects get-iam-policy <project-id>

# List custom roles (frequently readable without broad permissions)
gcloud iam roles list --project <project-id>
gcloud iam roles describe <RoleName> --project <project-id>
```

Key permission to hunt for: `compute.instances.setMetadata` → privilege escalation.

### Azure: enumerate role scope and data-plane access

```bash
az account show
az role assignment list --assignee <object-id> --all --output table
az storage account list --output table
az keyvault list --output table
```

Separate management-plane roles from data-plane permissions. A principal that can see a storage account or vault may still need blob/key/secret-specific access to recover data.

---

## Phase 2 — Service-specific exploitation

Act on each Phase 1 discovery with the matching provider reference listed in [Resource routing](#resource-routing).

---

## Phase 3 — Credential pivoting

After every new credential set:
1. Confirm new identity.
2. Run `enumerate-iam` or `gcloud iam roles describe`.
3. Repeat Phase 2 with new permissions.

**Common multi-hop chains:**

```
AWS credential chain:
  AKIA#1 → s3:ListBuckets → list-object-versions → deleted CSV → AKIA#2
  AKIA#2 → ec2:DescribeSnapshots → dsnap → VHDX → Mimikatz → NTLM
  NTLM → impacket-psexec → SYSTEM → IMDS → ASIA (role with KMS)
  ASIA → kms:Decrypt → encrypted .ps1 → AKIA#3 embedded in plaintext
  AKIA#3 → secretsmanager:ListSecrets → flag or final secret

GCP credential chain:
  SA key (storage SA) → gsutil ls -a → deleted firestore.json
  firestore.json (Firestore SA) → list collections → user + TOTP seed
  SA key (storage SA) → gcloud secrets versions access v1 → reused password
  username + password(v1) + oathtool(seed) → web login → flag

ARN resolution:
  Unique ID (AROA...) → IAM trust policy trick → Trust relationships → ARN = flag
```

---

## Category-specific quick pivots

- **ARN unique ID given**: create IAM trust policy with the ID → view Trust relationships → AWS auto-resolves to full ARN.
- **Bucket challenge**: always run `list-object-versions` / `gsutil ls -a` first.
- **KMS challenge**: get role via IMDS from inside the EC2 instance; use that role to decrypt.
- **Snapshot challenge**: look for `WindowsImageBackup/` dir with `.vhdx`; Mimikatz or impacket-secretsdump, not samdump2.
- **GCP metadata challenge**: find `compute.instances.setMetadata` in custom role → SSH key injection.
- **Multi-service chain**: draw the pivot graph before acting; document every identity and permission.
- **Password reuse**: try all recovered secrets (all SM versions) as login passwords before cracking.
- **TOTP**: any base32 string in recovered data is a TOTP seed — generate OTP immediately.
- **Azure SAS token**: parse permissions, resource type, expiry, and signed resource before assuming it grants list or read access.
- **Azure Key Vault**: check secret versions before treating the latest value as final.
