# AgentSkills Specification Reference

Quick reference for the SKILL.md format. Source: https://agentskills.io/specification

## Frontmatter Fields

| Field | Required | Rules |
|---|---|---|
| `name` | Yes | 1–64 chars; lowercase letters, digits, hyphens only; no leading/trailing/consecutive hyphens; must match folder name |
| `description` | Yes | 1–1024 chars; describes what the skill does and when to use it |
| `license` | No | License name or path to a bundled license file |
| `compatibility` | No | 1–500 chars; environment requirements (OS, packages, network) |
| `metadata` | No | Arbitrary string key-value map for extra properties |
| `allowed-tools` | No | Space-delimited list of pre-approved tools (experimental) |

This repository's validator permits only the fields above; check host extensions separately before relying on them.

## Name Rules

```
Valid:   pdf-processing, data-analysis, code-review, gh-address-comments
Invalid: PDF-Processing  (uppercase)
         -pdf            (leading hyphen)
         pdf--processing (consecutive hyphens)
         pdf_processing  (underscores not allowed)
```

## Description Rules

- Should cover both *what* the skill does and *when* to activate it
- Include discriminating task contexts, file types, or domain terms; avoid exhaustive keyword lists
- Keep it within 1 024 characters
- The open specification accepts YAML string forms, including folded block scalars. This repository's `quick_validate.py` requires a plain or quoted string and rejects `description: >`, `>-`, and `>+`.
- This repository's validator also rejects `<` and `>` in descriptions; that is a local compatibility rule, not an open-spec constraint.

```yaml
# Good
description: "Extract PDF text and tables, fill PDF forms, or merge PDF files. Use for these document operations."

# Poor
description: "Helps with PDFs."
# Also poor: activates for adjacent tasks the skill does not support.
description: "Use for any document, report, form, or file conversion."
```

## Optional Fields Examples

```yaml
---
name: pdf-processing
description: "Extract PDF text and tables, fill PDF forms, or merge PDF files. Use for these document operations."
license: Apache-2.0
compatibility: Requires Python 3.10+, pdfplumber, pypdf
metadata:
  author: example-org
  version: "1.2"
allowed-tools: Bash(python:*) Read
---
```

## Progressive Disclosure

```
Discovery:  name + description
Activation: full SKILL.md body
On demand:  resources needed for the selected task
```

The specification recommends a body under 5000 tokens and a `SKILL.md` under 500 lines. These are upper guidelines, not targets or validator rules; routing sections also consume context. Split independently needed subtasks instead of waiting for a size threshold, and keep each resource focused. Host discovery and context limits can differ.

One host limit is hard: after auto-compaction Claude Code re-attaches only the first 5,000 tokens of each invoked skill, within a 25,000-token budget shared by all invoked skills and filled from the most recent ([skill content lifecycle](https://code.claude.com/docs/en/skills#skill-content-lifecycle)). There, a body over that size loses its tail mid-session, including any routing placed at the end.

## File Reference Syntax

Use relative paths from the skill root inside SKILL.md:

```markdown
See [references/REFERENCE.md](references/REFERENCE.md) for details.
Run the extraction script: `scripts/extract.py`
```

Keep references one level deep. Avoid chains (A → B → C).

## Validation

```bash
# Official CLI
skills-ref validate ./my-skill

# malskill repository validator (not bundled with a standalone skill)
python <repo-root>/scripts/quick_validate.py ./my-skill
```

## Packaging

The `.skill` file is a standard zip archive with a `.skill` extension. The folder structure inside the zip preserves the skill directory name.

```
my-skill.skill (zip)
└── my-skill/
    ├── SKILL.md
    ├── scripts/
    └── references/
```
