# Skill Triggering Tests

Use this reference when a skill may not activate from natural user prompts or may activate too broadly.

## What to test

Create small prompt fixtures:

- **Direct request**: user names the skill or concept.
- **Natural task**: user asks for work that should trigger the skill without naming it.
- **Near miss**: adjacent task that shares terminology but should not trigger.
- **Pressure prompt**: user asks to skip formalities, go fast, or “just do it”.

## Fixture shape

```markdown
Prompt: realistic user request
Expected skill: skill-name or none
Reason: triggering phrase, symptom, file type, or boundary
```

Use natural prompts with varied phrasing, detail, formality, and indirect intent. Include realistic paths or domain details when relevant. Avoid trivial negative cases with no overlap. Keep should-trigger prompts substantive: a host that auto-selects skills consults them for complex or specialized work and may handle a simple one-step request (e.g. "read this file") directly, so a non-trigger on a trivial prompt may reflect task triviality rather than a description defect; it does not establish the cause.

Test discovery with the skill catalog the agent will actually see, including overlapping skills. Check which descriptions the host exposes: a host with a listing budget can shorten them or list a skill by name alone. Claude Code drops the descriptions of the least-invoked skills first when the listing overflows ([limits and settings](https://code.claude.com/docs/en/skills#skill-descriptions-are-cut-short)). Inspect the visible text rather than assuming a universal truncation limit. A dropped description is a catalog-size problem: rewording that skill does not restore it; trim descriptions across the catalog, list low-priority skills by name only, or raise the budget. Put the distinguishing task early and narrow competing descriptions instead of making every skill insist on activation.

## Manual pass criteria

- The skill activates when its guidance is needed for the task.
- The skill does not activate on near misses.
- The agent reads the body instead of only following the description shortcut.
- The resulting behavior satisfies the task contract, not just mentions the skill.

## Description tuning

If the skill under-triggers, clarify the missing intent or task context. If it over-triggers, add the smallest meaningful boundary. Do not stuff the description with synonyms or copy exact phrases from failed fixtures.

Avoid workflow summaries in descriptions when they tempt the agent to skip reading the skill body. The description should route the agent; the body should run the process.

Rerun the affected fixture matrix after changing the description, body, or target runtime. For substantial description optimization, repeat prompts to account for nondeterminism and keep a fixed held-out set for selecting the best revision.
