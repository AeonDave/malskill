---
name: design-before-implementation
description: "Clarify or stress-test a proposed design before implementation. Use when requirements, interfaces, alternatives, or success criteria are unclear. Skip a separate design phase for an already specified local fix."
license: MIT
compatibility: "Agent workflow guidance for coding and skill curation."
metadata:
  author: AeonDave
  version: "1.3"
---

# Design Before Implementation

Identify the decisions that could cause rework before implementing them. Match the design effort to the uncertainty and consequences.

## Establish the contract

- Inspect the current implementation, applicable instructions, and relevant tests before proposing a replacement.
- Resolve factual questions from those artifacts first. When online research is permitted, check an external dependency in its versioned primary source using the host's search, fetch or browser tools. For a comparison across conflicting sources, [deep-research-generic](../../knowledge/deep-research-generic/SKILL.md) can help. If evidence is unavailable, state which choice depends on it.
- State the outcome in the affected user's or consumer's terms. For an ambiguous requirement, give one concrete situation, the action, and a result that distinguishes the possible readings. Leave the test layer and private API open until they affect feasibility.
- Separate independent deliverables only when that clarifies ownership, dependencies, or validation.
- Ask about missing information only when it materially changes scope, authorization, data integrity, or a costly design choice. Continue independent work while waiting.

In a design discussion, group choices the user can answer independently. Defer a question whose relevance depends on an earlier answer, then drop it if that branch closes. For example, whether access must be revocable can decide between a download and a hosted report. The lifetime of a hosted link can wait until that choice is made. Explain the tradeoff behind a recommendation so the user can disagree with it.

## Choose and execute

Compare alternatives when a real tradeoff remains; do not manufacture options for a settled requirement. Record the selected approach and the assumption that would invalidate it.

An implementation request can already authorize routine design decisions and reversible edits. Do not insert a new approval gate solely because several files change. Honor an explicit design-only request and any actual restricted action.

For a substantial design, summarize the outcome, approach, interfaces/artifacts, validation, and unresolved decisions. Omit empty sections. A short explanation may suffice for a local change.

Load [references/design-gates.md](references/design-gates.md) when reviewing a substantial design, testing its clarity with an independent reader, or resolving contradictory requirements.

Use `software-architecture` for module boundaries, public contracts, state ownership, and failure tradeoffs; `implementation-planning` when dependencies or a handoff warrant an executable plan; and `verification-before-completion` when reconciling delivered behavior with the design.
