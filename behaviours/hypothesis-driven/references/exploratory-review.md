# Questions for a security assessment

Identify the claim that would change the assessment. “The code violates its contract”, “the shipped product is affected”, and “this deployment saw exploitation” require different evidence.

| Starting point | Question worth asking | Where to look first |
|---|---|---|
| A bug submission says two readers disagree on the same record. | Does the format require one interpretation, allow both, or leave this input undefined? | Compare the cited format revision and original bytes with the claimed result. Disagreement can localize a question even when neither implementation has yet been shown wrong. |
| A report assigns a published vulnerability to a release because its upstream version matches. | What evidence would distinguish an affected build from one with the fix backported under the same upstream version? | Check the package revision against the distributor's advisory. Use [cve-search](../../../knowledge-offensive/cve-search/SKILL.md) when the decision depends on the shipped build. |
| Two incident reports agree on an event. | Are there two observations, or did both reports inherit the same collector's interpretation? | Follow both records back to their first observation. For events on different clocks, use [timeline correlation](../../../offensive-techniques/forensic-technique/references/timeline-correlation.md). |
| An assessment reports that every component passed a check. | Would a component that supplied no result appear anywhere in that report? | Compare the expected inventory with the records admitted to the denominator. For the conclusion the available coverage supports, use [evidence-before-claims](../../evidence-before-claims/SKILL.md). |

For a report citing a public exploit, identify which assertion is still open. Product applicability belongs with [CVE applicability and threat signals](../../../knowledge-offensive/cve-search/SKILL.md#prioritize-without-conflating-signals). A claim about a particular incident needs records attributable to that incident.

## What does the perimeter map establish?

An inventory calls a service internal, a configuration snapshot permits a connection, and the traffic export is empty. All three can be accurate. Match the service, endpoints, direction and time in each record. The inventory describes intended use, the configuration models what it permits, and the collector records what it could see during its collection window.

For a question about current policy, use the effective configuration for the relevant date. For a question about traffic that occurred, establish whether this collector covered those endpoints and that traffic class, and whether records were skipped. Even a complete quiet interval leaves open a permitted connection that nobody attempted. Re-querying the same export cannot recover missing coverage. [AWS configuration model](https://docs.aws.amazon.com/vpc/latest/reachability/how-reachability-analyzer-works.html) · [Flow log coverage limits](https://docs.aws.amazon.com/vpc/latest/userguide/flow-logs-limitations.html)
