# Recon Operations Playbook

Load when deciding whether an OSINT relationship is established, choosing the next discriminating check, or closing a bounded investigation. Use [evidence-before-claims](../../../behaviours/evidence-before-claims/SKILL.md) for the general claim workflow; apply the source and relationship checks below to OSINT records.

---

## Claim and evidence contract

Keep one evidence row per consequential claim in the existing report, table or graph:

`subject + relationship + object | observed record/field | source locator + collection time + effective time | supported conclusion | uncertainty/alternative | next check`

- Bind the record to the exact subject, relationship and period. An API request succeeding, a file existing, or a tool reporting a match does not establish that its contents support this claim. Retain the relevant raw field or excerpt; inspect it before upgrading the conclusion.
- Separate what the record says from the interpretation. A source's organization label, a user's lead or a model ranking starts a candidate; it cannot establish ownership, employment or current service use by itself.
- Trace independent provenance. Two aggregators copying one registry entry remain one underlying record. Repeated matches or different record types do not create independent support when the same controller or configuration explains them. For consequential attribution, seek corroboration from a genuinely independent origin addressing the same relationship and period; explain when it remains unavailable.
- Before pursuing a favored candidate, name a plausible alternative and the observation that would distinguish it. Verify the distinguishing condition itself before excluding a candidate. If all candidates fail, revisit that condition and the source coverage.
- Keep `not checked`, retrieval failure, no match within checked coverage, and contradictory evidence distinct. Restrict a negative conclusion to the queried identifiers, sources and time interval.
- When an empty response is unexpected or a source/parser may have changed, inspect the raw response and use an available bounded known-answer control. A failed control leaves a collection gap; a passing one validates that path, not complete target coverage.
- If a supporting artifact becomes unavailable, preserve any retained evidence and narrow the claim to what remains inspectable. When new evidence changes the conclusion, retain the earlier assessment and the reason for the change.

Use the following evidence states, or the project's equivalent labels:

| State | Requirement |
|---|---|
| **TENTATIVE** | Indirect evidence or an unresolved premise; name the missing check. |
| **FIRM** | The bounded observation is established from an inspected source or artifact; a further identity/control inference can remain tentative. |
| **CONFIRMED** | Evidence directly validates or independently corroborates this exact claim, with material contradictions resolved and scope/time retained. |

No fixed count of signals grants confirmation. A confirmed DNS answer can coexist with unresolved legal ownership. Explain confidence in the inference separately from whether the underlying observation was verified. See [ICD 203 analytic standards](https://archive.dni.gov/files/documents/ICD/ICD-203.pdf) for source quality, assumptions, uncertainty and competing explanations.

---

## Detectability and back-off

Tag each operation before running it:

- **LOW**: passive datasets/APIs, CT logs, historical archives, metadata fetches.
- **MEDIUM**: targeted read-only probes to live endpoints (auth realm checks, limited enum).
- **HIGH**: scanning/fuzzing/high-request volume or protocol enum likely to generate alerts.

Back-off ladder when detection signs appear (`429`, captcha, sudden `403`, WAF page, banner drift):

1. Reduce concurrency, add jitter.
2. Stop noisy path, pivot to passive sources.
3. Record the response and observation time. A block is not evidence that the underlying resource is absent.
4. For `429`, honor `Retry-After` when supplied. A change of IP, identity, or time window does not grant access; if access remains denied, report the coverage gap.

---

## Choose the next check and stop

- List the few unresolved claims that can change the requested decision. Start with the check that best separates their plausible explanations; cost and available coverage break ties. Once an exact identifier resolves an ambiguity, follow it instead of returning to broad name searches.
- Expand only when a possible result could change the conclusion, confidence or supported scope. A larger corpus, repeated query or additional tool is not progress unless it addresses a remaining uncertainty.
- Stop when the requested decision is supported, an explicit operator limit is reached, or no feasible discriminating check remains. Report the supported level, unresolved alternatives and missing evidence; do not promote the strongest remaining candidate just to finish.

For costly or consequential attribution, give an independent reviewer the evidence and proposed relationship; ask for the strongest supported counterexample or missing premise. Resolve a substantive challenge or lower the conclusion. Reviewer agreement is not a new primary source.

---

## Asset-graph discipline

For repeated pivots, use typed nodes and relationships in the existing table or graph. A short investigation does not need a graph engine.

Recommended node types:

- `domain`, `subdomain`, `ip`, `asn`
- `webapp`, `api_endpoint`, `certificate`
- `email`, `person`, `org`
- `repo`, `secret`, `bucket`

Recommended edge types:

- `resolves_to` (`subdomain -> ip`)
- `announced_by` (`ip -> asn`)
- `hosts` (`domain -> webapp`)
- `uses_cert` (`webapp -> certificate`)
- `mentions` (`repo -> secret`)
- `owns`, `operates`, `uses_service`, `employs` (state the exact relationship; do not collapse them into `belongs_to`)

Attach each asserted relationship to its evidence row and validity period. Keep separate nodes for unresolved identities; a merge requires evidence of the same entity, not a shared name or provider.

Keep rejected matches and irrelevant collector hits in the evidence record with the exclusion reason; omit them from the active relationship view. Recollection alone does not reverse an exclusion: reconsider its reason before restoring the item.

---

## Report the supported result

- Lead with the answer at the supported scope, then the evidence rows that establish it.
- Include collection coverage and source failures once; give each unresolved relationship its next useful check.
- Keep observations, inferences and recommendations distinct. A relationship shown on a diagram must not imply a stronger conclusion than its evidence row.
