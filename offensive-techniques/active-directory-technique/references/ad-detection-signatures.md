# AD Attack Detection Signatures

Key Windows Event IDs triggered by AD attacks:

| Event ID | Meaning | Attack it reveals |
|----------|---------|-------------------|
| 4624 | Successful logon | Lateral movement, PTH |
| 4625 | Failed logon | Password spraying |
| 4648 | Explicit credential logon | Runas / explicit credential use |
| 4662 | Operation on directory object | DCSync |
| 4741 | Computer account created | NoPac, RBCD setup |
| 4742 | Computer account modified | NoPac (sAMAccountName rename) |
| 4768 | Kerberos TGT requested | Golden Ticket by absence: 4769 with no preceding 4768 for the account |
| 4769 | Kerberos service ticket requested | Kerberoasting, cross-forest |
| 4771 | Kerberos pre-auth failed | AS-REP Roasting |
| 4720 | User account created | RBCD / persistence |
| 4738 | User account changed | ACL abuse, UPN change (ESC9) |
| 4765 | SID History added | SID History injection |
| 5136 | Directory object modified | DACL changes, RBCD, AdminSDHolder |
| 7045 | Service installed | PSExec, Skeleton Key |

MITRE ATT&CK primary mappings:

| Phase | TTPs |
|-------|------|
| Enumeration | T1087.002, T1069.002, T1018 |
| Kerberos attacks | T1558.003 (Kerberoasting), T1558.004 (AS-REP), T1558.001 (Golden/Diamond), T1558.002 (Silver) |
| Credential access | T1003.006 (DCSync), T1557.001 (LLMNR/NBT-NS), T1649 (ADCS) |
| Lateral movement | T1550.002 (PTH), T1550.003 (PTT), T1021.002 (SMB), T1021.006 (WinRM) |
| Persistence | T1484 (Domain Policy), T1098 (AdminSDHolder), T1556.001 (SSP/Skeleton) |
| Trust escalation | T1134.005 (SID History), T1558.001 (ExtraSID Golden) |
