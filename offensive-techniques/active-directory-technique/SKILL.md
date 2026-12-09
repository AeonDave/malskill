---
name: active-directory-technique
description: "AD decision support; LDAP/SMB/Kerberos, BloodHound graph, ADCS, NTLM relay risk, ACL/trust paths, evidence-first routing."
license: MIT
compatibility: "Windows Active Directory environments; domain auth context required for most phases."
metadata:
  author: AeonDave
  version: "2.2"
  language: multi
---

# Active Directory Technique

Goal: move from **domain foothold or low-privilege credential to domain dominance** via the shortest confirmed path.

## When this technique applies

- Shell or credential on a domain-joined host (from post-exploit-technique).
- Valid domain user credential (from phishing, spray, NTLM relay, or credential harvest).
- Network access to DC ports (88/Kerberos, 389/LDAP, 445/SMB, 636/LDAPS).
- Red team / pentest requiring AD attack path documentation.
- Need to validate ACL-based privilege paths such as `GenericAll`, `WriteDacl`, `WriteOwner`, or `GenericWrite`.

## Boundary with other skills

- **Input from `post-exploit-technique`**: shell on domain host, harvested NTLM hash or plaintext.
- **Input from `network-technique` §Case E**: NTLM relay setup (Responder + ntlmrelayx).
- **Recon phase**: use `recon-technique` for initial attack surface mapping; this skill assumes you are inside the domain.
- **Cracking**: NTLM/Kerberos hashes from this skill → `cracking-technique` for offline cracking.
- **Lateral movement tooling**: `network-technique` §Case D/H for proxychains and NetExec.

## Initial triage

Before taking action, classify the starting point and choose the shortest low-noise path.

- **Starting state**: do you have a shell on a domain host, a low-priv domain credential, relayed auth, or only network reachability?
- **First questions**: what domain are you in, what are the lockout rules, is SMB signing enforced, is AD CS present, and what high-value principals or paths already exist?
- **Immediate actions**: confirm domain context, collect the minimum graph/evidence needed to rank attack paths, then choose one path at a time.
- **Tool-family direction**: start with AD graph/enumeration skills (`bloodhound`, `sharphound`, `powerview`, `enum4linux-ng`); use lateral-movement tools such as NetExec and Impacket for targeted checks.
- **Escalation rule**: prefer the shortest confirmed privilege path over broad spraying or host-by-host movement.

## Agent operating model

```
Entry point classification:
  A. Shell on domain host (no creds yet) → Phase 1 → Phase 2
  B. Low-privilege domain credential → Phase 2 directly
  C. Network access only (no creds) → Phase 3 (NTLM relay/poisoning) first
  D. Child domain compromised → Phase 7 (domain trust escalation)

Loop:
  1. Domain enumeration — map attack surface.
  2. Credential attacks — obtain additional hashes/tickets.
  3. NTLM relay & poisoning — capture and relay without cracking.
  4. Certificate abuse — obtain domain auth via ADCS.
  5. Lateral movement — reach high-value targets.
  6. Domain dominance — DCSync, Golden/Silver/Diamond ticket, persistence.
  7. Domain trust escalation — child-to-parent, cross-forest.

Shortest path: BloodHound path from current user to Domain Admin → execute that path.

OPSEC noise levels (tag every command before execution):
  QUIET    : LDAP/DNS queries, BloodHound stealth collection, Kerbrute enum, Snaffler targeted
  MODERATE : Standard SMB/LDAP enum, Kerberoasting, AS-REP, Coercer, Inveigh/Responder
  LOUD     : DCSync, PSExec (creates service), BloodHound -c All, Mimikatz on host, NoPac
```

Do not brute-force domain accounts blindly — AD lockout policies are common. Spray once with confirmed policy.

## Quality gates

- Lockout policy confirmed before any spray.
- BloodHound path identified before blind lateral movement attempts.
- NTLM relay verified: target list only includes hosts without SMB signing.
- Certificate abuse: template vulnerability class confirmed before request.
- DCSync: krbtgt hash validated (forge test TGT and confirm service access).
- Domain trust: child domain SID and parent EA SID confirmed before ticket forging.
- Diamond Ticket: AES256 key used (RC4 triggers detection).
- NoPac: MachineAccountQuota > 0 verified before exploitation.
- All escalation steps documented with exact commands and timestamps.
- Evidence files named: `{tool}_{domain}_{YYYYMMDD_HHMMSS}.{ext}`.

## Anti-patterns

- Password spraying without lockout threshold check → account lockouts → detection.
- BloodHound collection with `-c All` on large domain without rate control → logs flooded.
- Treating DCSync hash dump as "complete" without validating krbtgt for Golden Ticket.
- Using mimikatz directly on EDR-monitored host without evasion → immediate alert.
- Lateral movement to every reachable host instead of targeting BloodHound DA path.
- Golden Ticket with RC4 encryption → detectable by etype mismatch with domain policy.
- Running Snaffler against entire domain without targeting → excessive SMB traffic.
- Skeleton Key on DC without confirming LSASS protection status → crash risk.

## Resource routing

Match the current phase or blocker, then read the named file before acting:

- [references/ad-enumeration.md](references/ad-enumeration.md) — BloodHound query catalog, PowerView cheatsheet, LDAP query patterns, trust enumeration, Snaffler, LLMNR/NBT-NS poisoning, credential hunting. Read for Phase 1 depth beyond the baseline below, and in Phase 2 for password spraying, Pre-Windows 2000 machine accounts, and LAPS/gMSA reads.
- [references/ad-acl-abuse.md](references/ad-acl-abuse.md) — ACL abuse methodology: GenericAll, WriteDACL, WriteOwner, GenericWrite, shadow credentials, RBCD, and reversible proof paths. Read before acting on any ACL edge from BloodHound or PowerView.
- [references/kerberos-attacks.md](references/kerberos-attacks.md) — Kerberoasting, AS-REP, delegation abuse (unconstrained/constrained/RBCD), Diamond Ticket, NoPac/sAMAccountName spoofing, double-hop workarounds, ticket forgery. Read for Phase 2 Kerberoasting/AS-REP, delegation or RBCD abuse, Phase 5 pass-the-ticket, and Phase 6 DCSync, Golden/Silver/Diamond Ticket, NoPac.
- [references/kerberos-time-skew.md](references/kerberos-time-skew.md) — Load when Kerberos authentication fails with `KRB_AP_ERR_SKEW` or Clock skew too great. Covers `faketime` and `ntpdate` synchronization.
- [references/kerberos-only-and-badsuccessor.md](references/kerberos-only-and-badsuccessor.md) — Load when NTLM is disabled for LDAP, RC4 is banned for AS-REQ, shadow credentials fail with `KDC_ERR_PADATA_TYPE_NOSUPP`, or you need to exploit BadSuccessor (dMSA) in single-actor or split-identity mode.
- [references/ntlm-relay.md](references/ntlm-relay.md) — Relay chain setup, coercion methods, relay target selection, SOCKS relay for tool chaining. Read for Phase 3: LLMNR/NBT-NS/mDNS poisoning, SMB signing check, coercion (Coercer, PetitPotam), ntlmrelayx impact options.
- [references/ad-services-abuse.md](references/ad-services-abuse.md) — AD-integrated DNS (ADIDNS) record injection via LDAP, rogue WSUS server attack chain (DNS poison + TLS cert + SYSTEM exec), MS DNS record format. Read when broadcast poisoning is not viable and a DNS record must redirect a service, or for rogue WSUS.
- [references/certificate-abuse.md](references/certificate-abuse.md) — ADCS ESC1-16 attack chains (incl. EKUwu/CVE-2024-49019), certificate auth, CA enumeration, PKINIT, shadow credentials, Golden Certificate, TLS service impersonation (non-PKINIT cert abuse for WSUS/SCCM/ADFS). Read for Phase 4 whenever AD CS is present, and for Shadow Credentials after a GenericWrite edge.
- [references/lateral-movement-ad.md](references/lateral-movement-ad.md) — Protocol × credential type matrix, WMI/DCOM/RDP/WinRM/SMB patterns, detection signatures to avoid. Read for Phase 5: SMB/WinRM/MSSQL execution, credential extraction after local admin, PrintNightmare.
- [references/rodc-attacks.md](references/rodc-attacks.md) — RODC Golden Ticket and KeyList Attack: kvno encoding, PRP prerequisite, krbtgt_XXXXX extraction, forge/reveal commands and caveats. Read when an RODC is compromised.
- [references/domain-persistence.md](references/domain-persistence.md) — AdminSDHolder, Skeleton Key, SSP backdoor, DSRM abuse, DCShadow, Golden Certificate persistence. Read in Phase 6 for persistence.
- [references/domain-trust-attacks.md](references/domain-trust-attacks.md) — Child-to-parent escalation, cross-forest external-boundary RID≥1000 ExtraSID bypass + SeBackupPrivilege remote read, cross-forest Kerberoasting, trust key abuse, SID history, Diamond Ticket with ExtraSID. Read for Phase 7 (entry D) or any cross-domain/cross-forest path.
- [references/ad-detection-signatures.md](references/ad-detection-signatures.md) — Windows Event IDs and MITRE ATT&CK mappings per AD attack. Read when tagging OPSEC noise, picking a quieter variant, or mapping findings for the report.

→ Server Auth EKU certs for TLS impersonation (rogue WSUS/SCCM/ADFS): `references/certificate-abuse.md §TLS Service Impersonation` + `references/ad-services-abuse.md §Rogue WSUS`.

---

## Phase 1 — Domain enumeration

Map the domain before attacking. BloodHound gives the full graph; PowerView for targeted queries.

### No credentials yet, shell on a domain-joined *nix host

Bootstrap valid usernames before any other Phase 1/2 step.

```bash
/usr/sbin/realm list -a                       # confirm domain-joined + realm name
getent passwd <candidate_user>                # validate via NSS/SSSD, no auth needed
```

With root, read the local SSSD cache directly for a full user/group list without any domain credential.

→ Full technique: `references/ad-enumeration.md` §Domain user/group enumeration from a domain-joined *nix host.

### BloodHound collection

```powershell
# SharpHound (on target, Windows)
.\SharpHound.exe -c All --zipfilename bh_data.zip

# bloodhound-python (from attack host, Linux)
bloodhound-python -u <user> -p <pass> -d <domain> -ns <dc_ip> -c All
```

Import zip into BloodHound. Key queries:
- **Shortest path to DA**: `Shortest Paths to Domain Admins from Owned Principals`
- **Kerberoastable users**: `List all Kerberoastable Accounts`
- **AS-REP roastable**: `Find AS-REP Roastable Users`
- **Unconstrained delegation**: `Find Computers with Unconstrained Delegation`
- **LAPS**: `Find computers where LAPS is enabled`
- **Owned → admin paths**: mark each compromised principal as Owned

See `offensive-tools/windows/bloodhound/`, `offensive-tools/windows/sharphound/`.

### PowerView targeted queries

```powershell
Import-Module .\PowerView.ps1

# Domain context
Get-Domain; Get-DomainController
Get-DomainPolicy | Select -ExpandProperty SystemAccess  # lockout policy!

# Users and groups
Get-DomainUser -Properties samaccountname,memberof,useraccountcontrol,pwdlastset,lastlogon
Get-DomainGroupMember "Domain Admins"
Get-DomainGroupMember "Enterprise Admins"

# Computers
Get-DomainComputer -Properties dnshostname,operatingsystem,lastlogontimestamp

# ACL abuse paths
Find-InterestingDomainAcl -ResolveGUIDs | Where-Object {$_.IdentityReferenceName -match "<username>"}

# Local admin enumeration (noisy — avoid unless targeted)
Find-LocalAdminAccess
```

See `offensive-tools/windows/powerview/`.

Validate ACL edges before acting on them. BloodHound pathing is the starting point; live DACL confirmation prevents stale graph edges and helps choose the lowest-change proof path. Use `references/ad-acl-abuse.md` for rights-to-impact mapping and safe execution discipline.

### enum4linux-ng (from Linux attack host)

```bash
# Full domain enumeration via SMB/RPC
enum4linux-ng -A -u <user> -p <pass> <dc_ip>

# Users, groups, shares, password policy
enum4linux-ng -U -G -S -P -u <user> -p <pass> <dc_ip>
```

See `offensive-tools/windows/enum4linux-ng/`.

→ Full enumeration patterns: `references/ad-enumeration.md`.
