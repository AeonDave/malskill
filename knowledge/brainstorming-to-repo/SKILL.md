---
name: brainstorming-to-repo
description: "Turn a project kickoff, voice discussion or meeting notes into a reviewed brief, a runnable repository and a coding-agent handoff. Use for project setup rather than an isolated edit."
license: MIT
metadata:
  author: AeonDave
  version: "1.2"
---

# Brainstorming to repository

## Capture the decision, not the transcript

Establish the project, working directory and whether this session is exploratory or ready for implementation. On a live call, ask at a natural pause only when the answer changes an interface, constraint, deployment target or acceptance check. Keep a checkpoint across interruptions. Mark missing audio or unseen screen shares as gaps, not decisions.

On the closing cue, return a concise minute and incorporate corrections. Save one versioned brief, e.g. `docs/brief.md`, with:

- the goal, first end-to-end milestone and explicit non-goals;
- agreed decisions, their consequences and owners where assigned;
- unresolved alternatives, blockers and assumptions that would change the design;
- the first task, concrete example input and observable acceptance check.

Keep raw conversation, credentials and unrelated chat out of the brief. If the workspace does not exist yet, return the brief inline and identify its intended path.

## Prepare a workspace a human can run

Inspect the existing README, repository instructions and build entry points before proposing a layout. Prefer the existing stack and local conventions. For each capability gap, identify whether to reuse, adapt or create a skill. Record the source revision of a vendored copy. Discovery, copying and enabling a skill are distinct operations.

- **README.md:** prerequisites, non-secret sample configuration, startup, observable smoke check, logs and shutdown. Use `readme-md-creator` when available.
- **AGENTS.md:** source map, development boundaries, exact build and test commands and completion criteria. Use `agent-md-creator` when available. Link to the operational instructions instead of copying them.
- **docs/:** preserve decisions and operations in editable source. When a PDF is a deliverable, include the LaTeX source, a reproducible project-local or containerized build and the PDF generated from that revision. Rebuild and open it; distinguish an old artifact from a successful build.

Keep dependencies local or containerized, with lockfiles or reproducible toolchain versions. For a service using Compose, verify the documented commands from a clean checkout or isolated copy. Example for a POSIX shell:

```sh
# Run in a fresh checkout. Supply the project's smoke command and arguments.
[ "$#" -gt 0 ] || exit 2
project="smoke-$$"
docker compose -p "$project" config --quiet || exit $?
rc=0
docker compose -p "$project" up -d --build --wait && "$@" || rc=$?
docker compose -p "$project" logs --tail 50
cleanup=0
docker compose -p "$project" down || cleanup=$?
[ "$rc" -eq 0 ] || exit "$rc"
exit "$cleanup"
```

Check the resolved ports, bind mounts, external resources and [explicit volume names](https://docs.docker.com/reference/compose-file/volumes/) before starting: a different project name does not isolate those. Use disposable data for checks. Capture startup and smoke-test results before cleanup; a successful shutdown must not mask a failed check. Without a health check, [`--wait`](https://docs.docker.com/reference/cli/docker/compose/up/) can mean only that a container is running. Ordinary [`down`](https://docs.docker.com/reference/cli/docker/compose/down/) leaves named volumes intact.

## Hand off once

Return the brief location and revision, workspace, first task, blockers and checks actually run. Use `handoff` for a separate implementation session. Bind the host’s authenticated launch control to the reviewed revision, workspace and task, not a phrase in mixed audio. Deduplicate repeated cues using that tuple; after a lost response check for an existing run before retrying. Record the host's run ID or report that dispatch is unconfirmed or unavailable.

Keep local startup, implementation dispatch and deployment separate. For a known deployment target document prerequisites, rollout, health verification and data-preserving rollback. Distinguish documented procedures from actions actually verified.
