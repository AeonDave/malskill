---
name: hypothesis-driven
description: "Frame open research questions, brainstorm competing explanations, or choose evidence that would distinguish them. Use when the next question is unclear, observations conflict, or a cause remains uncertain."
license: MIT
metadata:
  author: AeonDave
  version: "1.5"
---

# Hypothesis-Driven Investigation

Use this to decide what is worth asking or what would settle a question already on the table. Skip it for a fully specified routine change.

## When the question is still open

Start with what someone wants to know or decide. Separate the property they care about from the proxy currently used to judge it. Imagine two plausible situations in which the current evidence looks the same but the right conclusion differs. Which additional observation would tell them apart?

If all your ideas rely on the same assumption, change perspective. Work backward from the consumer's decision, vary a condition that every example held fixed, or ask how the observation itself was produced. If another field suggests an analogy, identify the relationship that would need to carry over and one difference that could break it. Keep the alternative if it yields a different prediction or exposes a missing premise. When asked for ideas, give the most useful question first, the evidence that could answer it, and why its answer matters. Stop there.

Load the reference that matches the distinction the question turns on:

- [Security assessments](references/exploratory-review.md) for a perimeter claim, reported defect, vulnerability applicability, or disagreement between incident records.
- [Software reviews](references/software-review-questions.md) for frontend state, unclear design contracts, or generated code that agrees with its own tests.
- [Mathematical claims](references/mathematical-claims.md) when a pattern, witness, or finite search is being used to support a broader statement.
- [Cryptographic conformance](references/cryptographic-conformance.md) when two implementations agree and an independent observation is needed to interpret that agreement.
- [Measurements and benchmarks](references/measurement-questions.md) when an aggregate result could change because the population or workload changed.

## When testing an explanation

1. **Establish the baseline.** State what was observed and under what conditions. Keep the original evidence. Reduce a noisy case only while it preserves the same discrepancy. Separate observations, assumptions and unknowns.
2. **Generate alternatives.** Explain how each candidate could account for the observation. Causes can coexist. Include an error in the measurement when that would also fit the evidence. Leave untestable candidates open.
3. **Choose the next check.** Predict how each plausible outcome would change the answer or the next decision, including an inconclusive result. Weigh those differences against the cost and credibility of the check. Splitting four candidates into two equal groups can be less useful than isolating the one that changes what you do. When individual observations are ambiguous, check whether their combination or a deductive argument distinguishes the candidates.
4. **Test the prediction.** Write down the expected observation and what would count against the explanation before inspecting the result. Control competing influences or state how the comparison distinguishes them. Use a known case to check the observation method when a missing or unexpected result matters. If you change the method mid-run, record which results are comparable.
5. **Update the explanation.** Record the conditions, observation and verdict. Distinguish support, refutation, an inconclusive comparison and a check that could not be made. A result predicted by several explanations leaves them in contention. Reopen a discarded explanation when new evidence challenges its dismissal.
6. **Conclude at the strength of the evidence.** For a diagnosis, connect the proposed cause to the observation and explain which expectation was violated. Give the best surviving alternative if the evidence cannot distinguish it. For a general claim, state the domain covered and what would justify extending it.

If the task includes a correction, make the smallest change the explanation predicts, then compare the original case with a relevant control. Report recovery separately when the cause is still uncertain. Stop when the question has been answered to the required standard or the remaining gap cannot be closed with the available evidence and reasoning. For an unresolved question, name the missing observation or argument and what it would settle.

For a short investigation, the question, evidence, limits and next decision suffice. When comparing several runs or handing work off, keep the mechanism, prediction, falsifier, input or source, conditions, result and verdict together. Load [hypothesis patterns](references/hypothesis-patterns.md) for an observation matrix and worked comparisons, or [cognitive biases](references/cognitive-biases.md) when successive attempts share the same reasoning error.

If an external fact could distinguish candidates and online research is permitted, check the primary source directly with the available search, fetch or browser tools. Optional research skills are [known-problem-hint-research](../../knowledge/known-problem-hint-research/SKILL.md) for a missing clue and [deep-research-generic](../../knowledge/deep-research-generic/SKILL.md) for a question that needs multiple sources. In offline work, identify the unresolved premise and use the evidence at hand.

Use `design-before-implementation` when the remaining choice is what to build, `systematic-debugging` for a narrowed code defect, and `loop-control-and-pivots` when repeated attempts add no evidence. Use `evidence-before-claims` for a consequential conclusion and `verification-before-completion` for a delivery claim.
