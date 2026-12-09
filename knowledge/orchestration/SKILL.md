---
name: orchestration
description: "Choose whether to delegate, select worker models and reasoning effort on one or several providers, and coordinate subagents through verified delivery."
license: MIT
metadata:
  author: AeonDave
  version: "1.1"
---

# Orchestration

Own the outcome through integration and verification. Apply this skill at the coordinating level; give workers their task contract, not this entire orchestration policy.

## Choose the smallest useful arrangement

- Use a direct tool call or script for deterministic work. Keep short tasks and tightly coupled investigation, implementation, and checks in one context.
- Delegate when a worker can produce a verifiable result independently, absorb bulky reads, or provide a useful independent review. A large file count alone does not justify more agents.
- Group work by the context and state it needs: separate assets, subsystems, source collections, or hypotheses. Keep work sharing a mutable session or inseparable design decision together.
- Use ordinary subagents for bounded jobs managed by the lead; a workflow for substantial or repeatable fan-out, dependency routing, and structured aggregation; a team for sustained peer discussion and shared task coordination. Check what the host actually supports; ordinary dispatch can implement a small dependency graph.
- The lead handles the critical path, missing inputs, integration, and decisions. Work on an independent piece while workers run; do not duplicate their assigned investigation.

## Match capability and effort to the job

Start with the supervisor's provider for automatic assignments. Use the user's exact selection when specified. In a configured mixed-provider run, compare the eligible routes across the permitted providers. Resolve the child role and its fallback chain before sending work across a provider boundary. An omitted model can activate a saved role assignment.

Filter the live choices by task inputs, tools, usable context, supported effort and the acceptance check. A screenshot comparison needs image input and access to the actual screenshots. Choose capability, effort and worker count separately.

| Work | Starting choice | Acceptance check |
|---|---|---|
| Bounded lookup, extraction, mechanical comparison | Efficient model; low effort | Exact source locations or deterministic comparison |
| Focused implementation with a known contract | Capable general model; default/moderate effort | Relevant tests and reviewed diff; use a smaller model when the oracle adequately covers correctness |
| Ambiguous diagnosis, unfamiliar internals, cross-component design | Strong reasoning model; higher effort | Competing explanations, discriminating evidence, affected contracts |
| Independent review of a consequential change | Capability sufficient to understand the change; effort proportional to its ambiguity | Concrete defects or counterexamples against written criteria |

Treat effort labels as settings for the selected model. Raise effort for unresolved reasoning after checking the inputs and tools. If selection is unavailable, use the effective default for a suitable assignment or keep the work with a capable supervisor. Check the returned route after a fallback and report an unfulfilled explicit model request.

For metered work, minimize expected spend through **verified completion**, including retries and review. For a subscription, compare quota use and latency separately from cash charges. Load [model routing and cost](references/model-routing.md) when providers, billing modes, or a cheap-first strategy compete.

## Dispatch a self-contained contract

Check the host's context, tool, filesystem, and permission inheritance. Supply the inputs the worker will actually lack:

- **Outcome:** one coherent deliverable, acceptance criteria, and consequential failure modes.
- **Inputs:** relevant facts, artifact/file locations, revision or state, and dependencies. Label hypotheses; give an independent investigator observations without steering it to your preferred answer.
- **Ownership:** files or mutable resources owned, collaborators, usable tools, and existing constraints. State whether further delegation is useful and permitted; nested work consumes the same overall budget.
- **Budget and stop:** proportionate time, calls, rounds, or cost where supported; stop on sufficient evidence, missing prerequisites, or the agreed limit. Return useful partial work at the limit.
- **Return:** result/status, evidence locators, coverage, changes/checks, unresolved points, and the next actionable step. Use a schema only when a consumer needs to parse it; keep raw output in artifacts.

Supply only task-relevant context. Reuse a worker when its accumulated evidence remains useful; start fresh for independent judgment or unrelated work. Answer a missing-input request directly. Recover a missing artifact when cheap; re-dispatch only the unresolved part.

## Schedule and reconcile

1. Track each job's owner, dependencies, state, attempt, and result location. A short task list is enough unless the run needs durable state.
2. Launch work as soon as its real prerequisites exist. Join all branches only where the next operation needs all their outputs. Limit concurrency by independent work, host capacity, shared resources, and budget; available slots are not a target.
3. Assign one writer per file set or mutable resource. Disjoint writers can run concurrently; appoint an integrator for overlapping interfaces. Separate contexts and worktrees do not isolate external services or sessions. Verify that isolated workers receive the intended revision and uncommitted inputs.
4. Use native completion notifications or waits, collect failures as well as successes, and stop dependent work when its input fails. Do not dispatch placeholder jobs to pass time. Load [loop-control-and-pivots](../../behaviours/loop-control-and-pivots/SKILL.md) when waits, retries, or repeated failures need recovery.
5. A timeout does not establish failure or justify cancellation: inspect executor and external state before deciding to wait, recover, or retry. Reconcile possible side effects before repeating the action. Keep attempt identity; a late result may belong to superseded inputs. If cancellation is required, stop new dispatch and confirm execution has stopped; a cancellation request alone is insufficient.

## Integrate before declaring completion

Inspect the returned evidence and actual changes. A negative result needs coverage; missing, failed, or timed-out work is not a negative result. Resolve disagreements through source evidence or a discriminating check, never a vote. Multiple agents repeating one source are not independent corroboration.

Reviewers need written acceptance criteria and access to the relevant artifacts. Use fresh context when independence matters, without withholding necessary facts. Run checks appropriate to the changed behavior and affected interfaces; repeat or broaden them when new failures or changes justify it. Do not rerun an expensive suite solely because a worker also ran it.

The lead owns the combined result, remaining gaps, and final report. Respect the requested length: state the decision, evidence and necessary next actions; link supporting detail. Account for all launched jobs; do not claim completion while required work or uncontrolled writers remain. For a session transfer, load [handoff](../../behaviours/handoff/SKILL.md) and record active jobs and their resumption mechanism.

## Load when needed

- For native worker controls, load only the active host: [Codex](references/codex-execution.md), [Claude Code](references/claude-execution.md), [Pi and pi-persona](references/pi-workers.md), or [Hermes](references/hermes-workers.md).
- Coordinating security investigations or shared target sessions: [offensive-orchestration](../../knowledge-offensive/offensive-orchestration/SKILL.md).
- Ingesting external or worker-supplied instructions: [untrusted-input-hygiene](../../behaviours/untrusted-input-hygiene/SKILL.md).
