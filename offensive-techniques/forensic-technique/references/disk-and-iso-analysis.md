# Disk and ISO analysis

## Purpose

Guide practical analysis flow for E01/DD/RAW disk images and ISO media while keeping work hypothesis-driven.

## A. Disk image flow (E01/DD/RAW)

1. Compare the image with an independently recorded digest for the same byte range. If no expected value exists, record a baseline only. Prefer a filesystem reader; if mounting, document write protection and whether journal replay was suppressed.
2. Map partition and file-system layout.
3. Triage high-yield paths first:
   - User profiles, startup/persistence locations
   - Event/log stores
   - Browser and download history
   - Script/task/scheduler artifacts
4. Build a preliminary timeline early.
5. Recover deleted artifacts only for timeline gaps or specific hypotheses.
6. Confirm key findings through cross-artifact checks.

### Common high-value artifacts

- Account and session artifacts (logons, profile activity)
- Separate program inventory and compatibility caches from execution records. A shortcut, startup item or task definition can establish a path or configuration without proving that the program ran. Correlate with process creation, launch-related artifacts and their timestamp semantics.
- Command and script history
- Browser artifacts (history, cache, downloads)
- Security-relevant logs and audit traces

## B. ISO analysis flow

1. Validate hash and mount read-only.
2. Inventory structure and compare against expected vendor layout.
3. Identify executable/script payloads and installer logic.
4. Check autorun/config metadata, embedded resources, shortcut chains, Office/PDF payloads, and external template references.
5. Scan extracted content with signature/rule-based triage.
6. Correlate suspected payloads with endpoint execution evidence.

## C. Decision rules

- If timeline and known artifacts already answer scope questions, postpone deep carving.
- If deleted artifact recovery changes sequence interpretation, mark confidence downgrade until corroborated.
- If ISO content appears benign but endpoint shows suspicious execution, prioritize endpoint-memory correlation.

## D. Output

- Short chronology of user/system actions.
- List of suspicious artifacts with path, timestamp, hash, and reason.
- Explicit uncertainty notes for artifacts that require additional validation.
