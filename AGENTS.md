# AGENTS.md — malskill

## Skill change workflow

Before creating or editing a skill, read [skill-creator](knowledge/skill-creator/SKILL.md). When writing or reviewing an `AGENTS.md`, use [agent-md-creator](knowledge/agent-md-creator/SKILL.md).

1. Hold the mantra: **quality and added value only — brief, clear, specific, useful**. Every skill must help an agent act on its task. A line earns its place by changing what an agent does on a real task: name the failure or gap the current text leaves (wrong rule, missing mechanism, stale fact), or drop the edit. No justification, storytelling, statistics, or filler.
2. **Context and method, not basics.** Assume competence: leave out what the reader already knows (definitions, tutorials, generic background). Keep what changes the outcome — non-obvious mechanics, tradecraft, decision criteria, failure modes, and working flows that reach the goal.
3. **Correctness over completeness.** Ground technical claims (SID-filter rules, CVE behavior, flag/tool semantics) in a real run or primary source. A subtly-wrong rule is worse than an omission because agents act on it — when unsure, state the precise condition, not lore.
4. **Correct the step, keep the procedure.** A fix targets the wrong specific; it does not replace a command, script, field list or checklist with a summary, a caveat or a pointer to "verify". Put the condition or correction next to the content it qualifies. Before deleting a line, check with `git grep` that the information exists elsewhere in the tree; if it does not, fix or qualify it, and when a specific cannot be verified, state what is unverified instead of removing the technique around it. A removed or corrected instruction must leave the workflow complete: give the working replacement or the precise blocker, never a comment followed by orphaned commands. Edit existing skills in place; after a full-file rewrite, review every removed line in the diff for operational content and restore it.
5. **Knowledge, not policy.** A skill does not decide what may be done; the model and the project that loads it do. No authorization checks, scope restrictions, disclaimers, misuse warnings, or approval stops, and no scope or permission sections. Do not add them; remove them where you find them. The one exception is a skill whose subject is that policy (for example `behaviours/rules-of-engagement`). Mechanics are knowledge and stay: state what an action requires, changes, breaks, or logs at the step it affects. Removing boilerplate never means removing, softening or shortening the technique it surrounded.
6. Clarify the exact gap first, then pick the smallest change. External advice (an article, vendor guide, spec recommendation, another skill library) is a hypothesis, not a gap: adopt it for a failure reproduced or traced in this tree, check limits and field semantics against the primary source, and run `git log -S"<term>" -- <skill-dir>` first — a rule already tried and removed needs new evidence to return. **Default to enriching:**
   - **new skill** — only when no existing skill's `description` would ever route a user here
   - **enrich an existing skill** — parent `SKILL.md` is the right place
   - **new reference** — only when the subtask loads independently of the parent's other references
   - **enrich an existing reference** — deep-dive exists but has a real gap
   - **one canonical home per fact** — a technique that spans layers (tool/technique/ctf) is documented once where it is most actionable and cross-referenced from the others, never copied
   - **wire new depth into routing** — a new reference, helper script, or major section is dead weight unless the parent `SKILL.md` points to it with an explicit "load when…" trigger; a script is named by its `scripts/<file>` path in the instruction that runs it
7. Finish with the [skill change checks](#skill-change-checks). Keep README categories and documented commands aligned with the actual tree.

## Skill change checks

Run these commands from the repository root:

- `python scripts/quick_validate.py <skill-dir>` for each changed skill. Fix the specific frontmatter error it reports. The validator can exit successfully with an unfinished-content warning. Resolve it before packaging.
- `python scripts/sweep_skills.py <skill-dir>` for Markdown links, placeholder markers and workstation paths. Sweep the affected category when several skills in it change. A broken link fails the command. Inspect reported markers and paths even on success, and fix genuine findings in the change. Use `--ctf-check` to check non-CTF material for challenge-specific wording.
- `python scripts/check_changed_files.py` once for changed-file hygiene.
- Every changed skill Markdown file is attested in the same change: by a category digest in `.assurance/claims.yaml` when the whole category was reviewed, otherwise by a `content_currency.reviewed_changes` receipt (review date, base and revision commit, per-path digest from the committed tree) with the evidence in `.assurance/reviews/` — mechanics in the [README](README.md#repository-maintenance). Touched content without a receipt is unfinished work for the next pass.

## Tooling & Commands

- Scaffold a new skill: `python scripts/init_skill.py <skill-name> --path <target-dir> --resources references`
- Validate all skills: `python scripts/validate_all.py .`
- Audit the whole tree and refresh the assurance evidence package — frontmatter/link proofs, routing-wiring, CATALOG/README alignment, and per-category content-currency staleness (attestation dates/cadence in `.assurance/claims.yaml`): `python scripts/assurance_check.py [--no-write] [--strict]`
- Package one skill: `python scripts/package_skill.py <skill-dir>`
- Install interactively: `.\install.ps1` (PowerShell) or `./install.sh` (Bash)

Repository maintenance tools belong in the root `scripts/`: discovery, analysis, validation, hygiene, scaffolding, packaging, and repeatable project updates. Use these canonical entrypoints; do not keep copies or compatibility wrappers inside skills. Put their regression tests in root `tests/`. A skill's own `scripts/` may contain helpers for that skill's task, such as artifact triage or creating an extension in another project; these are not malskill maintenance tools. Keep installer callsites and README commands current when moving tooling.

Write shared tooling for Windows, Linux, and macOS. Resolve bundled resources relative to the installed script and test paths containing spaces. If a helper depends on a particular OS, name that prerequisite where the skill invokes it.

## Repository Structure & Boundaries

`malskill` is an offsec-curated skill set. Support skills (`coding/`, `knowledge/`, `ai/`, etc.) exist only to improve the active security task.

- `offensive-tools/`: Tool-specific usage guides, syntax, and flags.
- `offensive-techniques/`: Tool-agnostic methodology, tradecraft, and attack paths. Do not turn these into tool manuals.
- `offensive-coding/`: Offensive development (BOFs, loaders, EDR evasion, OS internals).
- `offensive-hardware/`: Hardware-focused assessments (device compromise, firmware extraction).
- `offensive-ctf/`: Challenge-derived patterns. Use as a support layer for real-world tasks when artifacts or workflows match; avoid platform-specific writeup culture.
- `knowledge/`: Meta-skills (skill-creator, research helpers, orchestration, doc automation).
- `knowledge-offensive/`: Assessment research, CVE applicability, public test-artifact review, security-task orchestration, and prompts for security tooling.
- `harness-dev/`: Vendor-specific agent and extension authoring for security workflows.
- `behaviours/`: Cross-cutting discipline skills (evidence gates, hypothesis-driven work, loop control, reading budget, verification, untrusted-input hygiene, operator modes).
- `coding/`, `ai/`, `hardware/`: Support categories.

## Skill Structure & Conventions

- **YAML Frontmatter**: Required in `SKILL.md`. `name` must match the folder name exactly (lowercase hyphens).
- **SKILL.md body**: Keep it focused and concise. Focus on baseline workflow, routing, and task guidance.
- **references/** files: Load-on-demand deep dives extending the skill for specific subtasks.
  - Pattern: Broad parent skill first, then narrowest reference that adds concrete task value.
  - DO NOT use references as catalogs, study guides, READMEs, or general background.
- **scripts/** & **assets/**: Deterministic executable helpers and templates.
- **No Meta-justifications**: Keep benchmarks, "why this exists", and design defense out of `SKILL.md` and `references/`. Rationale must be reduced to terse, actionable rules.
- **No Workspace Spillage**: Do not commit workstation-specific absolute paths or usernames. Use portable placeholders (`<workspace-root>`, `/path/to/thing`).
- **Code Comments**: English, technical, precise, brief. Explain intent/edge cases, not obvious syntax.

## Pull requests

- **PR Titles**: `[skill-name] Short descriptive title`. Make one new skill per PR, or group related fixes together.
