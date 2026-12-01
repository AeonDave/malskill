# Pi Extension API Surface

## Table of Contents

- [Imports](#imports)
- [API Index](#api-index)
- [Factory](#factory)
- [Events](#events)
- [Providers](#providers)
- [Tools](#tools)
- [Commands And Input](#commands-and-input)
- [UI](#ui)
- [State](#state)
- [Rendering](#rendering)
- [Modes](#modes)
- [Additional API](#additional-api)
- [Errors](#errors)

## Imports

```ts
import type { ExtensionAPI, ExtensionContext } from "@earendil-works/pi-coding-agent";
import { Type } from "typebox";
import { Text } from "@earendil-works/pi-tui";
```

Use Node built-ins with `node:` imports:

```ts
import { spawn } from "node:child_process";
import path from "node:path";
```

## API Index

Use the current exported declarations for exact signatures. Sections below show the main surfaces; load [codemode-and-mcp.md](codemode-and-mcp.md), [virtual-models.md](virtual-models.md), [themes.md](themes.md), and [advanced-redesign.md](advanced-redesign.md) for depth.

Events — `pi.on(event, handler)` returns an unsubscribe function. See the [event table](#events).

Register capabilities (`pi`):

- `registerTool`, `registerCommand`, `registerShortcut`, `registerFlag` / `getFlag`
- `registerMessageRenderer`, `registerEntryRenderer`, `registerMarkdownTransformer`, `registerToolRenderer`
- `registerProvider` / `unregisterProvider`
- `registerMcpServer` / `unregisterMcpServer` / `getMcpServers`
- `registerVirtualModel` / `unregisterVirtualModel`

Messages and entries (`pi`):

- `sendMessage`, `sendUserMessage`, `appendEntry`

Session and tools (`pi`):

- `getActiveTools` / `setActiveTools` / `getAllTools`, `getCommands`, `getSettings`
- `setSessionName` / `getSessionName`, `setLabel`
- `setModel`, `getThinkingLevel` / `setThinkingLevel`
- `exec`, `events`

Context (`ctx`):

- `cwd`, `mode`, `hasUI`, `signal`, `model`, `scopedModels`, `thinkingLevel`
- `sessionManager`, `modelRegistry`
- `getContextUsage`, `getSystemPrompt`, `isProjectTrusted`, `isIdle`, `hasPendingMessages`, `abort`, `compact`, `shutdown`
- Tool-only (`ExtensionToolContext`, the fifth `execute` argument): `tools`, `executeTool`
- Command-only (`ExtensionCommandContext`): `getSystemPromptOptions`, `waitForIdle`, `reload`, `newSession`, `fork`, `switchSession`, `navigateTree`

UI (`ctx.ui`):

- Dialogs: `confirm`, `select`, `input`, `editor`, `notify`, `custom`
- Chrome: `setStatus`, `setWidget`, `setHeader`, `setFooter`, `setTitle`
- Working row: `setWorkingMessage`, `setWorkingVisible`, `setWorkingIndicator`, `setHiddenThinkingLabel`
- Editor: `setEditorText` / `getEditorText`, `pasteToEditor`, `addAutocompleteProvider`, `setEditorComponent` / `getEditorComponent`
- Themes: `getAllThemes`, `getTheme`, `setTheme`, `theme`
- Misc: `getToolsExpanded` / `setToolsExpanded`, `onTerminalInput`

## Factory

The extension entry point is a default export:

```ts
export default function myExtension(pi: ExtensionAPI) {
  pi.registerTool({ /* ... */ });
  pi.registerCommand("name", { /* ... */ });
  pi.on("session_start", async (event, ctx) => { /* ... */ });
}
```

Async factories are allowed, but Pi waits for them before normal startup. Use async factories only for required startup discovery such as model/provider listing.

Do not start long-lived resources in the factory. Start them lazily and close them from `session_shutdown`.

## Events

Core lifecycle:

```text
project_trust -> session_start -> resources_discover
user prompt -> input -> before_agent_start -> agent_start -> turn_start
tool use -> tool_execution_start -> tool_call -> tool_result -> tool_execution_end
turn_end -> agent_end -> agent_before_settle -> agent_settled
session changes -> session_before_* -> session_shutdown -> session_start
```

Common handlers:

```ts
pi.on("tool_call", async (event, ctx) => {
  if (event.toolName !== "bash") return;
  const command = event.input.command;
  if (typeof command === "string" && command.includes("rm -rf")) {
    if (!ctx.hasUI) return { block: true, reason: "Blocked dangerous command." };
    const ok = await ctx.ui.confirm("Dangerous command", command);
    if (!ok) return { block: true, reason: "Blocked by user." };
  }
});
```

Use event returns only where Pi documents a return shape. For gates, return `{ block: true, reason }` or mutate the event input in place when rewriting.

Useful event choices:

| Need | Event |
|---|---|
| Trust or decline project-local resources | `project_trust` |
| Rehydrate state, register session-specific tools | `session_start` |
| React to session rename or label change | `session_info_changed` |
| Add skill/prompt/theme paths | `resources_discover` |
| Intercept user text before agent run | `input` |
| Change prompt sections, tools, or guidelines per run | `before_agent_start` |
| Add/trim context before provider request | `context` |
| Own the full transcript including system messages | `context_with_system` |
| Inspect or replace provider payload just before HTTP send | `before_provider_request` |
| Mutate outgoing request headers in place | `before_provider_headers` |
| Inspect HTTP response status/headers | `after_provider_response` |
| Observe parsed provider stream events (read-only) | `provider_stream_event` |
| Intercept `!`/`!!` user bash commands | `user_bash` |
| Gate or rewrite tool args | `tool_call` |
| Inspect or alter tool result | `tool_result` |
| React to model change | `model_select` |
| React to thinking-level change | `thinking_level_select` |
| React to MCP server add/remove/exposure change | `mcp_servers_change` |
| Report waiting-for-user vs active work | `ui_prompt_start`, `ui_prompt_end` |
| Append entries and request one continuation | `turn_end`, `agent_before_settle` |
| Refresh per-turn footer/status data | `turn_end`, `agent_end` |
| Know Pi will not continue automatically | `agent_settled` |
| Override an idle prompt-cache refresh | `cache_warming_decision` |
| Prevent or customise compaction | `session_before_compact`, `session_compact` |
| React to a failed compaction | `session_compact_failed` |
| Prevent or customise tree navigation | `session_before_tree`, `session_tree` |
| Prevent destructive session operations | `session_before_switch`, `session_before_fork` |
| Release resources | `session_shutdown` |

Event contracts:

- `pi.on()` returns an unsubscribe function. Handlers added or removed during a dispatch apply to later dispatches, not the one in progress.
- `before_agent_start` exposes structured `systemPromptOptions` and a discriminated `messageType`. For `"user"`, `prompt` and optional `images` are available; for `"custom"`, `message` is the starting `pi.sendMessage(..., { triggerTurn: true })` message and there is no `prompt`. Narrow on `messageType` before reading either shape. Both kinds can receive a returned `message`; return early for `"custom"` when the handler only applies to user prompts.
- A run is busy during startup, including compaction checks and `before_agent_start`; `ctx.isIdle()` is false there. `pi.sendMessage()` queues into the starting run instead of starting a competing run. A `pi.sendUserMessage()` issued while a run is starting or active must choose `deliverAs: "steer"` or `"followUp"`. An abort requested during startup takes effect when the run begins.
- Prefer changing prompt sections, selected tools, or guidelines so Pi appends a transcript delta; returning `systemPrompt` or setting `forceSystemPrompt` replaces the whole prompt for that run.
- `turn_end` and `agent_before_settle` are the actionable boundaries: a handler can chain proposed `custom`, `custom_message`, `context_edit`, or `compaction` entries and return `continue: true` for exactly one more model request. Guard the continuation condition or it loops. `agent_settled` is final and notification-only; use its `aborted` flag to distinguish cancellation. `agent_end` can precede automatic retries, compaction, or queued work.
- `tool_execution_end.durationMs` records execution time and is absent when the tool did not run. Do not substitute wall-clock time between lifecycle events.
- `context` transforms conversation messages without the prompt/tool system messages (Pi restores them after). Use `context_with_system` only when a request-local transform must own the complete transcript, keeping a system message at index zero.
- In `before_provider_request`, return a replacement payload for the next handler and the transport, or `undefined` to keep it. In `before_provider_headers`, mutate `event.headers` in place. Assign a string to set a header or `null` to remove it. Scope provider-specific changes to the intended request.
- `after_provider_response` observes HTTP attempts. A retry can emit several events for one turn, including a 429 with `event.headers["retry-after"]`. Coverage varies by transport. An error inside an established SSE stream or a WebSocket connection has no corresponding HTTP response event.
- `provider_stream_event` fires for each parsed provider event before normalization. Treat `event.data` as read-only; it is notification-only and not persisted.
- `mcp_servers_change` fires when registered MCP servers change; a replacement MCP extension reads the current set with `pi.getMcpServers()` on `session_start`.

For a handler that applies only to submitted user prompts, narrow the union before accessing `prompt`:

```ts
pi.on("before_agent_start", async (event) => {
  if (event.messageType !== "user") return;
  // event.prompt and event.images exist for this branch.
});
```

## Providers

For static models or an endpoint override on a supported protocol, start with `models.json`. Use `pi.registerProvider(provider)` for a native provider that owns authentication or live discovery. With native `refreshModels(context)`, pass `context.signal` to I/O and install the new snapshot through `context.publish({ update })` so synchronous `getModels()` reads it.

The `pi.registerProvider(name, config)` overload has a different contract. Its `refreshModels` returns the new model list. An endpoint/header override can omit `models` to preserve the built-in catalog. An explicit list replaces chat, image and classifier entries for that registration. Reuse an existing streaming API when the service implements its protocol. [Pi 1.7 provider guide](https://github.com/earendil-works/pi/blob/v1.7.0/packages/coding-agent/docs/custom-provider.md)

## Tools

Register tools with `pi.registerTool`. Tools may be registered at load time, on `session_start`, or later from commands/events.

```ts
const Params = Type.Object({
  action: Type.Enum(["status", "run"], { type: "string" }),
  target: Type.Optional(Type.String({ description: "Path, command, or item to process" })),
});

pi.registerTool({
  name: "example_tool",
  label: "Example",
  description: "Run a narrow operation. Use when the user asks for example status or execution.",
  promptSnippet: "Use example_tool for example extension status or execution.",
  promptGuidelines: ["Call example_tool with action=status before action=run when the target is unclear."],
  parameters: Params,
  async execute(toolCallId, params, signal, onUpdate, ctx) {
    onUpdate?.({ content: [{ type: "text", text: "Starting..." }], details: { params, cwd: ctx.cwd } });
    return {
      content: [{ type: "text", text: `Action: ${params.action}` }],
      details: { params, cwd: ctx.cwd },
    };
  },
});
```

Tool result rules:

- `content` is what the model sees.
- `details` is persisted and can support reconstruction or custom rendering.
- Final results and `onUpdate` partial results both require `details`; use `undefined` when none is needed.
- **Throw** from `execute()` to produce a failed tool result; the model sees an error. Returning an object without `isError` is a success regardless of content.
- Return `{ content, details, isError: true }` to report a failure that still carries data: the model sees an error, and codemode scripts still receive `structuredContent`. In a `tool_result` handler, returning `{ isError: true }` patches the result.
- `terminate: true` skips the agent's automatic follow-up, but only when every completed tool in the same batch also returns `terminate: true`. Use it for final structured-output tools.
- Include compact, actionable text. Put bulky structured state in `details`.
- Truncate large output: use `truncateHead`/`truncateTail` from `@earendil-works/pi-coding-agent` (defaults: 2000 lines / 50 KB). Save full output to a temp file and include the path in `content` when truncating.

`defineTool({ ... })` from `@earendil-works/pi-coding-agent` builds a typed definition to pass to `pi.registerTool`. Import TypeBox schema builders from `typebox` to preserve argument inference in standalone `tsc`. Pi validates the resulting JSON Schema with `pi-schema`, including coercion such as numeric strings to numbers. Implement refinements or custom decoding in `execute()`: TypeBox-only refinements, codecs and user-registered formats do not run during tool validation. [Tool parameter schemas](https://github.com/earendil-works/pi/blob/v1.7.0/packages/coding-agent/docs/extensions.md#tool-parameter-schemas-and-typebox)

### Structured output, exposure, and nested calls

- Declare `outputSchema` and return a matching `structuredContent` when the result is data. The model still gets `content`; codemode scripts get `structuredContent`. Tools without `outputSchema` reach scripts as their text `content`.
- `exposure` (`direct`, `model-only`, `codemode`, `deferred`, `hidden`), `namespace`, `annotations`, and `prepareLoadout` control how the model and other tools reach a tool.
- `ctx.executeTool(name, args, { signal, onUpdate })` runs another tool from inside `execute()`; `ctx.tools` lists the callable tools. These APIs are tool-context-only, not available in ordinary event or command handlers. The returned outcome contains `result`, `isError`, and optional `durationMs`; unknown tools, validation errors, blocked calls, and thrown tool errors return `isError: true` instead of rejecting.
- Load [codemode-and-mcp.md](codemode-and-mcp.md) for the full exposure model, nested-call accounting, codemode runtime, and MCP integration.

For subprocess tools:

- Pass `signal` (from the `execute` parameters or `ctx.signal`) to the process or kill on abort.
- Return stdout/stderr summaries, exit code, and decisive artifacts.
- Truncate deterministically and include where the full output was saved.

For parallel-safe file mutations:

```ts
import { withFileMutationQueue } from "@earendil-works/pi-coding-agent";
import { resolve } from "node:path";

async execute(_id, params, _signal, _onUpdate, ctx) {
  const abs = resolve(ctx.cwd, params.path);
  return withFileMutationQueue(abs, async () => {
    // read-modify-write inside the queue
    return { content: [...], details: {} };
  });
}
```

Use `withFileMutationQueue` whenever your tool reads then writes the same file, or when it may run in parallel with built-in `edit`/`write` on the same file.

When a tool must not run concurrently with other invocations of itself (shared in-memory state, ordered side effects), set `executionMode: "sequential"` in the tool definition. The default is `"parallel"`.

For session-resume compat, use `prepareArguments` to fold old call shapes into the current schema:

```ts
pi.registerTool({
  name: "my_tool",
  parameters: CurrentSchema,
  prepareArguments(args) {
    // runs before validation; normalize legacy field names here
    return args;
  },
  async execute(id, params, signal, onUpdate, ctx) { ... },
});
```

For typed `tool_call` handler input:

```ts
import { isToolCallEventType } from "@earendil-works/pi-coding-agent";
pi.on("tool_call", async (event, ctx) => {
  if (isToolCallEventType("bash", event)) {
    // event.input is { command: string; timeout?: number }
  }
});
```

## Commands And Input

Commands are user-facing slash commands:

```ts
pi.registerCommand("example", {
  description: "Show extension diagnostics",
  handler: async (args, ctx) => {
    ctx.ui.notify(`Args: ${args || "(none)"}`, "info");
  },
});
```

Use commands for user-controlled operations, settings views, diagnostics, reload flows, and editor helpers.

Use `input` event transforms for syntax that should work in normal prompts:

```ts
pi.on("input", async (event) => {
  if (event.source === "extension") return { action: "continue" };
  if (!event.text.includes("!{date}")) return { action: "continue" };

  return {
    action: "transform",
    text: event.text.replaceAll("!{date}", "Run date now"),
  };
});
```

Keep input transforms predictable. Do not hide network calls or destructive behavior inside prompt rewrites.

Input handlers must return one of:

- `{ action: "continue" }` to let normal prompt processing continue.
- `{ action: "transform", text, images? }` to replace the user input.
- `{ action: "handled" }` when the extension fully handled the input and no model turn should start.

## UI

Dialog methods:

```ts
if (ctx.hasUI) {
  const ok = await ctx.ui.confirm("Proceed?", "This changes session state.");
  if (!ok) return;
}
```

Pi emits notification-only `ui_prompt_start` / `ui_prompt_end` events around blocking `ctx.ui` prompts (`select`, `confirm`, `input`, `editor`, `custom`). The event carries `kind` and optional `title`; nested prompts coalesce into one span. Use them from status/footer integrations to show "waiting for user" instead of "running". Handlers are best-effort and not awaited.

Status and widgets:

```ts
ctx.ui.setStatus("my-ext", ctx.ui.theme.fg("dim", "my-ext idle"));
// placement: "aboveEditor" (default) | "belowEditor"
ctx.ui.setWidget("my-ext", ["My Extension", "Ready"], { placement: "belowEditor" });
```

Header, footer, title, working-row (`setWorkingVisible`, `setWorkingMessage`, `setWorkingIndicator`, `setHiddenThinkingLabel`), editor replacement, and `setToolsExpanded` are catalogued in the [API Index](#api-index); see [advanced-redesign.md](advanced-redesign.md) for chrome patterns. Theme methods (`getAllThemes`, `getTheme`, `setTheme`, `ctx.ui.theme`) and the theme file format are in [themes.md](themes.md).

Use `ctx.mode === "tui"` before custom components, keyboard handling, custom editors, games, or overlay-style UI.

Always provide non-interactive behavior:

- Deny risky gates by default.
- Allow safe diagnostics.
- Return an actionable message explaining how to run interactively if needed.

## State

`ctx.signal` — the current agent abort signal (defined during turn events; undefined when idle). Pass to `fetch`, `pi.exec`, subprocess helpers, and timers to support Esc-cancellation:

```ts
pi.on("tool_result", async (event, ctx) => {
  const res = await fetch("https://example.com/api", { signal: ctx.signal });
  return { details: await res.json() };
});
```

Closure state is acceptable for per-process caches only. Anything needed after `/reload`, `/resume`, restart, or fork must be reconstructable.

Tool-backed persistence:

```ts
return {
  content: [{ type: "text", text: "Added item." }],
  details: { items: nextItems },
};
```

Rehydrate:

```ts
pi.on("session_start", async (_event, ctx) => {
  for (const entry of ctx.sessionManager.getBranch()) {
    if (entry.type !== "message") continue;
    const details = entry.message?.details;
    // Validate shape before using.
  }
});
```

Use `pi.appendEntry(customType, data)` for extension-owned session entries that are **not** sent to the model; render them with `pi.registerEntryRenderer(customType, renderer)`. Use `pi.sendMessage({ customType, content, display, details }, { triggerTurn, deliverAs })` for a custom message that **is** sent to the model; render it with `pi.registerMessageRenderer(customType, renderer)`.

## Rendering

Use custom rendering when default output is too noisy or the tool has durable structured state.

Tool rendering:

```ts
import { Text } from "@earendil-works/pi-tui";

pi.registerTool({
  name: "status_tool",
  label: "Status",
  description: "Show status",
  parameters: Type.Object({}),
  async execute() {
    return { content: [{ type: "text", text: "ok" }], details: { ok: true } };
  },
  renderCall(args, theme) {
    return new Text(theme.fg("accent", "status_tool"), 0, 0);
  },
});
```

For tools you do not own, use `pi.registerToolRenderer((name, next) => ...)`. Resolvers run in extension load order; `next()` reaches the remaining resolvers and then the registered tool's renderers. `next() ?? mine` fills a missing renderer without replacing tool execution and works before an MCP tool has registered.

`ToolRenderContext.durationMs` is the recorded final execution time; it is undefined while running, for calls that did not run, or for old stored results. `outputPad` is the configured horizontal padding. A renderer with `renderShell: "self"` applies that padding itself; the default shell applies it for other renderers. Reuse `lastComponent` and call `context.invalidate()` when asynchronous renderer state changes.

Message rendering:

```ts
import { Text } from "@earendil-works/pi-tui";

pi.registerMessageRenderer("my-extension", (message, options, theme) => {
  const extra = options.expanded ? `\n${JSON.stringify(message.details, null, 2)}` : "";
  return new Text(theme.fg("accent", `[my-extension] ${message.content}${extra}`), 0, 0);
});
```

Use `registerMessageRenderer` for custom messages created with `pi.sendMessage` (model-visible). Use `registerEntryRenderer` for custom entries created with `pi.appendEntry` (not model-visible). Both receive `(entry, options, theme)` and must return a TUI `Component`.

Prefer compact collapsed views and useful expanded details.

## Modes

Mode behavior:

| Mode | `ctx.mode` | `ctx.hasUI` | Rule |
|---|---|---|---|
| Interactive terminal | `tui` | `true` | Full UI and TUI components |
| RPC | `rpc` | `true` | Dialogs/notifications work; custom TUI may not |
| JSON stream | `json` | `false` | No prompts; return text decisions |
| Print | `print` | `false` | No prompts; avoid UI-only flows |

SDK hosts using `createAgentSessionServices()` should report the returned `services.diagnostics`, which includes warnings such as an invalid `models.json`. With `AgentSessionRuntime`, drain `takeUnreportedDiagnostics()` at startup and after replacing the session so each diagnostic is reported once.

## Additional API

These are available from `ExtensionAPI` (the `pi` object) and are not covered in earlier sections.

```ts
// maxBuffer bounds stdout and stderr together. Check truncated before parsing output.
const { stdout, stderr, code, truncated } = await pi.exec("git", ["status"], { signal, timeout: 5000, maxBuffer: 64 * 1024 });

// Keyboard shortcuts
pi.registerShortcut("ctrl+shift+p", {
  description: "Toggle mode",
  handler: async (ctx) => { ctx.ui.notify("toggled", "info"); },
});

// CLI flags (readable via pi.getFlag("name"))
pi.registerFlag("plan", { type: "boolean", default: false, description: "Start in plan mode" });

// Send a user message as if typed (always triggers a turn)
pi.sendUserMessage("Continue from here.");
// During streaming, specify delivery mode ("steer" | "followUp"):
pi.sendUserMessage("/my-command", { deliverAs: "followUp", expandPromptTemplates: true });

// Manage active tools
const active = pi.getActiveTools();        // string[]
const all = pi.getAllTools();              // metadata for all tools
pi.setActiveTools([...active, "my_tool"]); // enable/disable

// Model and thinking level
const model = ctx.modelRegistry.find("anthropic", "claude-sonnet-4-5");
if (model) await pi.setModel(model);
pi.setThinkingLevel("high"); // "off"|"minimal"|"low"|"medium"|"high"|"xhigh"|"max"

// Session name and labels
pi.setSessionName("refactor-auth");
pi.setLabel(entryId, "checkpoint"); // bookmark for /tree; pass undefined to clear

// Remove a registered provider
pi.unregisterProvider("my-proxy");

// MCP servers for the current session (see codemode-and-mcp.md)
pi.registerMcpServer("jira", { url: "https://mcp.example.com/jira", exposure: "codemode" });
pi.unregisterMcpServer("jira");
const servers = pi.getMcpServers(); // read on session_start; watch mcp_servers_change

// Virtual models that route each request to a physical model (see virtual-models.md)
pi.registerVirtualModel({ provider: "router", id: "auto", name: "Auto", thinkingLevels: ["low", "high"], route });
pi.unregisterVirtualModel("router", "auto");

// Get commands (extension + prompt + skill commands)
const commands = pi.getCommands();

// Read merged settings (user + project)
const settings = pi.getSettings();

// Transform rendered markdown before display (returns the new markdown string)
pi.registerMarkdownTransformer((markdown, context) => markdown.replaceAll("\t", "  "));

// Graceful shutdown
ctx.shutdown(); // available from any event/tool/command

// Trigger compaction
ctx.compact({ customInstructions: "Focus on recent changes" });

// Read the current system prompt string
const prompt = ctx.getSystemPrompt();

// Check project trust state
const trusted = ctx.isProjectTrusted();
```

### ExtensionCommandContext

Command handlers receive `ExtensionCommandContext`, which extends `ExtensionContext` with session-control methods. These **cannot** be called from event handlers (risk of deadlock).

```ts
pi.registerCommand("my-cmd", {
  handler: async (args, ctx) => {
    await ctx.waitForIdle();
    if (args === "reload") {
      await ctx.reload();
      return;
    }
    // Continue only in the new session context after replacement.
    await ctx.newSession({
      withSession: async (ctx) => { await ctx.sendUserMessage("Continue."); },
    });
  },
});
```

`setActiveTools()` replaces the active set. Derive changes from `getActiveTools()` when preserving the session's current selection; an unconditional fixed list in `session_start` can overwrite tools restored on resume. Pi 1.3 restores tools activated during the session. CLI `--tools +name` and `--tools -name` modify that restored set; an explicit `--tools` name list, `--no-tools`, or `--no-builtin-tools` selects a set instead.

When a model id exists under multiple providers, recommend provider-qualified selection such as `--model anthropic/claude-sonnet-4-5`. Pi 1.3 prefers a provider with credentials, but a bare id can still be ambiguous. Resolve models with both provider and id. On model switches, Pi filters prior-model thinking blocks from the outgoing model context instead of flattening them to text; extension transforms should preserve structured content and leave model-specific thinking handling to Pi.

## Errors

Use these defaults:

- Gate denial: return `{ block: true, reason }`.
- Recoverable tool failure: return `{ content, details, isError: true }`.
- Programming/runtime failure inside a tool: throw and let Pi report the failed tool call.
- Event handler exceptions are logged; `tool_call` errors fail safe and block the tool.

Error content should tell the agent what can be retried, what is blocked, and what evidence was collected.
