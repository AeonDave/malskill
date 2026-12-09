# Codex execution

## Choose the worker

Inspect the collaboration tools exposed in the current client. The CLI's `codex agents` opens a session browser. Use the session's subagent controls for delegation. Where available, `codex debug models` shows the CLI catalog and supported effort levels. Check the dispatcher's choices before assigning a model from another client.

- For Codex CLI custom agents, inspect the selected role. A project can redefine a built-in such as `explorer`. Custom agents inherit the parent provider, MCP servers, sandbox and approval settings. They can disable supported capabilities. If a review requires enforced read-only access, check the parent's shell sandbox and the write capabilities of its other tools. [Custom agents and permissions](https://learn.chatgpt.com/docs/agent-configuration/subagents)
- For each of model and effort, the CLI resolves an explicit dispatch choice, then the configured subagent default, then the parent setting. Selecting a model at dispatch or through that default without specifying an effort uses the selected model's default effort. A custom agent file can override either resolved field. Inspect both fields when an exact pairing matters. [Model and effort resolution](https://learn.chatgpt.com/docs/agent-configuration/subagents#custom-agents)
- When the exposed `spawn_agent` schema couples full-history forks to inherited model and effort, select `fork_turns="none"` for a supported override and include the revision, constraints and evidence in the assignment. A fresh context also suits an independent reviewer. Keep the full-history fork for work that needs the lead's accumulated context.

## Coordinate the live run

- Check the worker's actual checkout before concurrent edits. In a shared workspace, child edits immediately affect other threads. Where the CLI exposes `--worktree`, it creates a worktree for the session it launches. Verify the base revision and required local inputs in that checkout.
- In the CLI, `/subagents` opens a worker thread for inspection. Interactive approval prompts can identify an inactive thread. In unattended runs a tool operation requiring fresh approval can fail. Return the specific blocker to the coordinator. [CLI thread and approval controls](https://learn.chatgpt.com/docs/agent-configuration/subagents#approvals-and-sandbox-controls)
- On surfaces exposing the mailbox actions, `send_message` queues information and `followup_task` starts a turn for an idle child. A `wait_agent` notification can be a question or progress update. Inspect the result and status before releasing dependent work. For a Responses API integration, the service executes these collaboration actions and the application handles its own tool calls. [Hosted multi-agent actions](https://developers.openai.com/api/docs/guides/responses-multi-agent)
