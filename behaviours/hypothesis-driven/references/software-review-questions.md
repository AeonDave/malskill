# Questions for software reviews

## Frontend feedback

A filter displays “0 results.” Does that count belong to the filter still selected? Choose two filters with known, different counts and trace which response updates the view when the older request finishes last. If the count is correct, a separate question remains. Can someone using a screen reader learn the count while focus stays on the filter? Follow the status update through the accessibility interface. A screenshot cannot establish what was announced. [Browser viewer review](../../../knowledge/skill-app-creator/references/browser-viewers.md) · [W3C on status messages](https://www.w3.org/WAI/WCAG22/Understanding/status-messages.html)

## Design under failure

A client times out while submitting a job. From the caller's perspective, a lost request and a committed job with a lost reply look alike. If the caller retries, may there be two jobs? Find the promised outcome in the caller's contract. Then ask which record would distinguish the two histories after a restart. If the contract leaves duplication open, settle that requirement before choosing a retry mechanism. [Design decisions](../../../coding-behaviours/software-architecture/references/architecture-decisions.md#quality-attribute-scenarios) · [HTTP retry semantics](https://www.rfc-editor.org/rfc/rfc9110.html#section-9.2.2)

## Generated code and its tests

A generated writer and reader pass a round-trip test using the default value. Could the writer omit the field and the reader silently restore that default? Start with a valid non-default value and inspect the stored representation against the format contract before the reader runs. This separates what the writer preserved from what the reader reconstructed. If omission of default values is allowed, an absent default is compatible with the contract. [Reviewing the value of a test](../../../coding-behaviours/testing-reliability/SKILL.md#review-the-value-of-a-test)
