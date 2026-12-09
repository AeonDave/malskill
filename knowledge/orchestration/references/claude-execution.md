# Claude Code execution

Load when coordinating work in Claude Code. Inspect the installed version, exposed tools, selected agent definition, and effective model settings. Use the current tool schema; a feature described online may be unavailable or disabled in this session.

After auto-compaction Claude Code re-attaches only the start of each invoked skill and can drop the skills invoked earliest. In a long session, invoke a skill again before relying on its later sections or when its rules stop being followed. [Skill content lifecycle](https://code.claude.com/docs/en/skills#skill-content-lifecycle)

## Select the mechanism

| Mechanism | Use when | Operating rule |
|---|---|---|
| Subagent | A focused worker can return to the lead | Use completion notifications or a foreground wait when the client supports it |
| Agent Team | Workers need sustained discussion, challenges, or shared task ownership | Check that teams are enabled; give teammates distinct ownership, coordinate through messages/tasks, and shut them down when finished |
| Dynamic Workflow | Scripted fan-out, branching, or repeatable orchestration would remove substantial lead bookkeeping | Check workflow availability, pilot a narrow slice, and retain explicit budgets, result identities, and failure handling |

Use the [subagent guide](https://code.claude.com/docs/en/sub-agents), [team guide](https://code.claude.com/docs/en/agent-teams), or [workflow guide](https://code.claude.com/docs/en/workflows) for the selected mechanism. Do not create a team for a simple batch or install a workflow framework to handle one small job.

## Subagents: make the dispatch effective

- Select an agent by its actual description, prompt, tools, and output contract. A built-in reader fits discovery; a general or custom worker fits tasks requiring edits or execution. Avoid loading unrelated role instructions into a bounded job.
- The Agent tool accepts a model family alias. An agent definition can pin a full model ID. Check the effective model and any set effort in `/tasks` when the choice matters. A forced subagent model, provider availability, an allowlist or `CLAUDE_CODE_EFFORT_LEVEL` can change the requested pairing. Explore often inherits its parent's model. [Subagent model and effort](https://code.claude.com/docs/en/sub-agents#choose-a-model)
- A conversation fork inherits history, system prompt, tools and model. Choose a fresh subagent for a different model or an independent review and supply the essential facts. Built-in Explore and Plan omit `CLAUDE.md` and the Git status snapshot at startup. [Fork behavior](https://code.claude.com/docs/en/sub-agents#how-forks-differ-from-other-subagents)
- In the interactive terminal, VS Code or desktop with fork mode on, most subagents run in the background. Continue independent work and use their completion notifications. Permission prompts can surface in the lead session. In print mode and the Agent SDK the lead can wait. Resume the same worker for targeted follow-up. [Background and foreground execution](https://code.claude.com/docs/en/sub-agents#which-subagents-run-in-the-background)
- Ordinary subagents share the checkout. For isolated edits request a worktree and verify its starting commit. By default Claude branches a subagent worktree from the default branch, which may omit the lead's feature commits. With teams enabled, a named non-fork call can become a teammate in the main checkout even if its definition requests isolation. Pass `isolation: "worktree"` on the call when it must run as an isolated subagent. [Subagent isolation](https://code.claude.com/docs/en/sub-agents#frontmatter-reference) and [team launch rules](https://code.claude.com/docs/en/agent-teams#how-claude-starts-agent-teams)

For model and effort resolution, environment overrides, and supported fields, consult [model configuration](https://code.claude.com/docs/en/model-config). When creating or changing agent definitions, load [claude-agents-creator](../../../harness-dev/claude-agents-creator/SKILL.md); keep configuration syntax there.

## Workflows: keep orchestration in the script

- Before authoring or changing a saved workflow script, load the host's bundled `workflow-authoring` skill and current API guidance. Do not invent a `Workflow` tool or transfer its API to another harness. Reload saved definitions as documented before testing the edit in the current session.
- Express actual dependencies. A `parallel()` join waits for every branch; put downstream work inside its own chain when it needs only that branch's result. Keep discovery, per-item processing, and cross-item aggregation separate where their inputs differ.
- Keep bulky intermediate results in script variables or artifacts. Give stages compact inputs and return only decision-relevant results to the lead. Reuse stable prompts/configurations when practical for caching; do not strip necessary context to manufacture cache hits.
- Handle empty input, failed or stopped agents, missing results, and partial completion explicitly. Validate a stage's result before passing it downstream. A null result is missing work, not proof that an item has no findings.
- Bound dynamic loops and total dispatch/retries explicitly. Concurrency limits, token targets, and cost warnings are different controls; inspect which are enforced by the current runtime. Measure total lead and worker usage before claiming savings.
- Inspect `/workflows` before relaunching. Replay follows agent start order. A failed agent or changed dispatch can rerun later agents that already succeeded. Check their side effects before retrying. If a stage requires human sign-off, end the workflow there and start the next after the decision. [Replay and run limits](https://code.claude.com/docs/en/workflows#which-agents-run-again)

## Teams: coordinate without duplicate work

Use the shared task list for ownership and prerequisites, and direct messages for actionable updates. Check stalled task state against actual worker status before reassigning it. Teammates may have different effective model or effort settings; verify selection instead of assuming every override propagated.

Confirm shutdown before cleanup. Check current resume support: a resumed lead conversation does not necessarily restore its teammates. Preserve completed artifacts and reconstruct only outstanding work.
