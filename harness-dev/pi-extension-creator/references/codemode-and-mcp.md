# Codemode, MCP, and Tool Orchestration

Load this when the task involves codemode scripts, MCP servers, tool exposure (`direct`/`codemode`/`deferred`/`hidden`), tool search, nested tool calls (`ctx.executeTool`), namespaces/annotations, `prepareLoadout`, or wiring these into the SDK. For the base tool-definition contract (parameters, `content`/`details`, rendering), use [api-surface.md](api-surface.md).

## Contents

- [Built-in extensions](#built-in-extensions)
- [Tool exposure](#tool-exposure)
- [Nested tool calls](#nested-tool-calls)
- [Structured tool output](#structured-tool-output)
- [Codemode runtime](#codemode-runtime)
- [Tool search](#tool-search)
- [MCP servers](#mcp-servers)
- [Register MCP servers from an extension](#register-mcp-servers-from-an-extension)
- [SDK wiring](#sdk-wiring)

## Built-in extensions

The built-in extensions are `codemode`, `tool-search`, `mcp`, and `llama.cpp`. They add the `codemode` and `tool_search` tools, MCP connectivity, and the llama.cpp provider. They are named `builtin:<name>` (for example `builtin:tool-search`) in errors, diagnostics, RPC source info, and bug reports.

- Disable globally or per project in the Built-in section of `pi config`, or set `"extensions": ["-builtin:mcp"]` in [settings](https://pi.dev/docs/latest/settings).
- `--no-extensions` (`-ne`) also disables built-ins. Load one explicitly with `-e builtin:<name>`; `pi -ne -e builtin:mcp` keeps only built-in MCP.
- SDK sessions do not load them (see [SDK wiring](#sdk-wiring)).
- Registering a tool/command/flag named `codemode`, `tool_search`, or `/mcp` replaces the matching built-in and emits a warning.

## Tool exposure

`exposure` on a tool definition controls how the model reaches it. "Callable" means reachable from other tools through `ctx.executeTool()` (listed in `ctx.tools`), as codemode scripts do.

| `exposure` | Declared to model | Callable | Notes |
|---|---|---|---|
| `direct` (default) | while active | while active | Activated on registration unless `defaultActive: false`. |
| `model-only` | while active | never | For orchestration or dialogs. Also honors `defaultActive: false`. |
| `codemode` | only if activated | whenever registered | Listed by the `codemode` tool. Not activated on registration. |
| `deferred` | only if activated | whenever registered | Like `codemode`, but codemode tools do not list it; `tool_search` can find and activate it. |
| `hidden` | never | never | Registered but unreachable. Re-register a tool with `exposure: "hidden"` to withdraw it (tools cannot be unregistered). |

- Read or replace the active set with `pi.getActiveTools()` / `pi.setActiveTools(names)`. An active tool's declaration can be hidden by `prepareLoadout`. Unknown names are ignored.
- `pi.getAllTools()` returns each tool's `exposure`, `namespace`, `annotations`, and `reachesTools`.
- `namespace: { name, aliases, description, instructions }` groups related tools, as MCP servers do. Codemode lists a namespace under one heading with its `description`; `instructions` is longer guidance that is not listed and is read by scripts with `describeNamespace(name)`. `aliases` let scripts look up the namespace by another name; MCP namespaces accept the server name as an alias.
- `annotations` are unverified MCP-style hints — `readOnlyHint`, `destructiveHint`, `idempotentHint`, `openWorldHint`. Missing hints take MCP defaults (not read-only, possibly destructive, open world). Permission gates can read them from `pi.getAllTools()` to decide which calls to confirm.

### Tools that reach other tools

If a tool's `execute()` calls `ctx.executeTool()`, declare `reachesTools(input)` on its tool definition. It returns `"all"` or a string array: return `"all"` when the call can discover or reach any tool; otherwise return an array of words that can name the tools or namespaces the call may reach. Those words can come from the input or from fixed targets in the implementation. Pi 1.2+ uses this declaration when MCP servers are still connecting: the MCP extension waits for matching servers before the call runs. A replacement for `codemode` or `tool_search` must declare its reach too, or MCP cannot reliably know which servers it needs to wait for. Matching is conservative: a returned word is matched against tool and namespace names it contains.

If a custom tool reads an MCP server name from `input.server`, return an array containing the matching namespace word, such as `["mcp__docs"]`; use `"all"` when the operation searches or enumerates across servers. A tool that always calls a fixed target can return an array containing that tool's name or namespace. Keep the reach calculation aligned with what `execute()` actually does.

### `prepareLoadout`

A tool that orchestrates others can adjust what the model sees while it is active with `prepareLoadout(loadout)`. It runs whenever the active tools change and receives the declared tools, the callable tools, and every registered tool with its exposure, namespace, and `getPromptGuidelines(name)`. It returns replacement `descriptions` for declared tools (including its own) and `hiddenDeclarations` (active tools whose declarations are omitted while they stay active and callable). Hidden declarations also leave the default prompt's tool rules and guidelines; present needed guidelines in the orchestrator's declarations. `codemode` and `tool_search` use this hook, `exposure`, and `ctx.executeTool()`, so another tool can implement that behavior under a different name.

## Nested tool calls

`ctx.executeTool(name, args, { signal, onUpdate })` is available only inside a tool's `execute()`. It returns `{ toolCall, result, isError, durationMs? }`; inspect `isError` and `result.structuredContent` or `result.content`. Tool failures return an error outcome instead of rejecting. The signal defaults to the calling tool's signal.

- Nested calls pass argument validation and the `tool_call` / `tool_result` handlers like model-issued calls, and emit `tool_execution_start`, `tool_execution_update`, and `tool_execution_end`. All carry `parentToolCallId`; their `toolCallId` is `<parent id>/<n>`.
- Results reach only the calling tool, not the transcript. The calling tool reports them itself (for example through `onUpdate` and `details`).
- The session keeps a bounded `nestedCalls` record on the calling tool's result message: name, arguments, status, duration, error — never results. Arguments over 8 KiB per call or 32 KiB per tool result are omitted, at most 256 calls are kept, and `complete: false` marks a truncated record.
- The `usage` of nested results at every depth is added to the calling tool's result `usage`, so a tool reports only its own usage.
- `ctx.tools` lists the tools `ctx.executeTool()` can call. A `tool_result` handler that redacts `content` should also replace `structuredContent`.

## Structured tool output

Declare `outputSchema` and return a matching `structuredContent` when the result is data:

- The model still receives `content`; programmatic callers such as codemode scripts receive `structuredContent` instead of the text.
- Tools without `outputSchema` are passed to scripts as their text `content`.
- To report a failure that still carries data, return the result with `isError: true` instead of throwing: the model sees an error, and scripts still receive `structuredContent`.

## Codemode runtime

The `codemode` tool runs model-written JavaScript in a QuickJS sandbox. Enable it without MCP with `"defaultTools": ["+codemode"]` in [settings](https://pi.dev/docs/latest/settings) or `pi --tools +codemode`. A CLI list of only `+name`/`-name` entries changes the default selection; plain names replace it, and the two forms cannot be mixed. To prevent automatic activation when an MCP server connects, set `"autoEnableCodemode": false` beside `mcpServers`.

Scripts call tools and emit output:

- `tools.<name>(args)` calls a tool; `ALL_TOOLS` lists callable tools.
- Output comes from `text(value)`, `image(dataUrlOrImageContent)`, `console.*`, and a top-level `return value`; `exit()` ends the script early. `image()` accepts base64 data URLs or image blocks, saves each image to a temp file named in the result, and rejects remote URLs. Never print image base64 through `text()`, `console`, or `return`.
- A first-line `// @options: {"max_output_tokens": 2000, "timeout_ms": 60000}` tunes the run. `max_output_tokens` (default 10000) keeps the output's start and end and writes the full text to a temp file named in the result. `timeout_ms` is a hard deadline, unset by default.
- `codemode.mode` in settings: `on` (default) keeps declared tools declared with call instructions; `only` hides them from the model and lists them in the `codemode` description.
- Pi 1.3 codemode workers propagate abort signals and enforce deadlines. Long-running extensions should honor the host's abort signal; avoid duplicating host worker lifecycle and timeout handling.

Tool discovery inside scripts:

- The `codemode` description inlines ordinary callable tool declarations within `codemode.inlineBudget` (default 3000 estimated tokens). Discover deferred tools with `searchTools()` or `tool_search`. For MCP servers see [Exposure](#exposure).
- `await searchTools(query, { limit, namespace })` ranks tools with BM25; `await describeTool(name)` returns one; filter `ALL_TOOLS` directly.
- `await describeNamespace(name)` returns a namespace's description, its instructions (an MCP server's instructions), and its tool names. For MCP use `describeNamespace("mcp__<server>")` or the server name; aliases also work with `searchTools(query, { namespace: alias })`.

Structured results in scripts:

- With an `outputSchema`, a call that returns `structuredContent` resolves to that value even on a reported error. Inspect `isError` on MCP `CallToolResult` and `exit_code` on `bash` results. A blocked or invalid call without structured output rejects.
- `tools.read()` returns text for text files and an image block for image files; pass that block to `image()` or an image-capable classifier.
- The structured `bash` output holds up to 1 MiB. On truncation, read `full_output_path` for the whole output. If saving failed, `full_output_error` explains why and only the retained tail is available.
- `store(key, value)` and `load(key)` keep JSON values across `codemode` calls; a storing script appends a `codemode-store` entry, so values survive resume and are branch-scoped. One value holds at most 262144 characters of JSON, all values at most 1048576.
- Select a credentialed model with `await models.getAvailableOfType("classifier")` or `"image"`. Call `models.classify(model, context)` for typed decisions. Image input requires a classifier whose `input` includes `"image"`.
- Call `models.generateImages(model, { input }, { aspectRatio: "16:9", size: "1K" })`. The third argument is optional. Use a provider-supported aspect ratio and resolution tier (such as `"1K"`, `"2K"`, `"4K"`), not pixel dimensions. For both APIs inspect `stopReason` and `errorMessage` before consuming answers or output. Emit image blocks with `image(block)`. [Pi 1.7 codemode model contracts](https://github.com/earendil-works/pi/blob/v1.7.0/packages/coding-agent/docs/codemode.md#models)

## Tool search

`tool_search` is off by default; enable it with `"defaultTools": ["+tool_search"]` or `--tools`. It ranks tools that are not declared yet (the same ranking as `searchTools()`) and declares the matches for the next model call. Loaded tools are recorded in the session like other tool changes, so they stay declared on that branch.

## MCP servers

Pi connects to MCP servers over stdio or streamable HTTP (the legacy SSE transport is rejected) and exposes their tools as `mcp__<server>__<tool>`.

### Configuration

User servers live in `~/.pi/agent/mcp.json`, project servers in `.pi/mcp.json` (read only after [project trust](https://pi.dev/docs/latest/security)). A project entry with transport fields replaces a same-named user entry; one without `command`, `url`, or `type` overrides only `enabled`, `exposure`, and `toolExposure`, preserving the user's transport and credentials. The file matches other MCP clients:

```json
{
  "mcpServers": {
    "filesystem": { "command": "npx", "args": ["-y", "@modelcontextprotocol/server-filesystem", "."] },
    "docs": {
      "url": "https://example.com/mcp",
      "headers": { "Authorization": "Bearer ${DOCS_TOKEN}" },
      "description": "Search and read the product documentation",
      "exposure": "codemode"
    }
  }
}
```

- stdio uses `command`, `args`, `env`, `cwd`; HTTP uses `url`, `headers`, `oauth`. Both support `timeout` (seconds, default 60), `enabled: false`, `exposure`, `toolExposure`, and `description`.
- Server names allow only letters, digits, `_`, and `-`; names differing only in `-` versus `_` collide. Tool-name punctuation becomes `_`; colliding tool names receive hash suffixes. `type` is optional (`command` selects stdio, `url` selects HTTP).
- `env` and `headers` values accept `${VAR}` or a whole-value `!command` (for example `"!echo Bearer $(gh auth token)"`).
- Use a concise `description` containing terms that identify the server's task. Tool search uses it in ranking and `describeNamespace()` returns it.

### CLI and session commands

In Pi 1.2+, `pi mcp list --json` reports `resources: true` when a server offers resources; it no longer returns resource and template counts. Connecting no longer fetches resource lists eagerly. Use the resource tools when you need to enumerate or read them.

- Shell (no session, no extensions loaded): `pi mcp add|remove|list|login|logout`. `pi mcp add <server> [--env K=V] [--cwd dir] [--exposure mode] [--description text] [-l] -- <command> [args...]` for stdio; `--url`, `--header K=V`, `--bearer-token-env-var NAME`, and `--oauth-*` for HTTP. `pi mcp list` connects to every enabled server and exits 1 on an invalid entry or a failed connection.
- In session: `/mcp` inspects connections, signs in, reconnects, changes exposure, and enables/disables servers. Run `/reload` after editing `mcp.json` outside the session.
- `--no-mcp` disables built-in MCP for one run; it does not disable an extension that replaces that support. `--tools` keeps MCP tools callable unless a selector starts with `mcp__`; use `--exclude-tools 'mcp__*'` to remove them by pattern.
- OAuth tokens are stored under the active agent directory in `mcp-auth.json`. Pi chooses CIMD or dynamic client registration with `clientRegistration: "auto"`. For a known incorrect authorization-server discovery result, `oauth.authServerMetadataUrl` can point at the trusted provider's metadata document. [Pi 1.7 MCP authentication](https://github.com/earendil-works/pi/blob/v1.7.0/packages/coding-agent/docs/mcp.md#authenticate-with-oauth)

### Exposure

For an MCP server, `codemode` (the default) activates codemode and registers the server's tools with deferred tool exposure. Scripts find them via the discovery APIs. Server exposure `deferred` instead activates `tool_search`. Both kinds of server appear in the system prompt's `mcp_servers` section. Their tools stay out of codemode's inline list as servers connect. Use `direct` for immediately declared tools or `hidden` to withdraw access. Override per tool with `toolExposure`: exact names win over `*` patterns, and the first matching pattern wins. [Pi 1.7 MCP exposure](https://github.com/earendil-works/pi/blob/v1.7.0/packages/coding-agent/docs/mcp.md#control-tool-exposure)

```json
{
  "mcpServers": {
    "github": {
      "url": "https://api.githubcopilot.com/mcp/",
      "exposure": "deferred",
      "toolExposure": { "search_code": "direct", "get_*": "codemode", "delete_*": "hidden" }
    }
  }
}
```

Resource-bearing servers add `list_mcp_resources`, `list_mcp_resource_templates`, and `read_mcp_resource`. Every MCP call passes through Pi's tool pipeline, so `tool_call`/`tool_result` handlers and permission gates apply; codemode-issued MCP calls carry the codemode call ID as `parentToolCallId`.

## Register MCP servers from an extension

`pi.registerMcpServer(name, config)` adds a server for the current session. `config` has the `mcpServers` entry shape plus `exposure`, `toolExposure`, `description`, `enabled`, and `timeout`:

```typescript
pi.registerMcpServer("jira", { url: "https://mcp.example.com/jira", exposure: "codemode" });
pi.unregisterMcpServer("jira");
```

- Servers registered during load connect at `session_start`; later registrations connect immediately. `unregisterMcpServer()` closes the connection.
- Registrations are not saved — register again on every load (for example from the extension's own settings).
- A file-configured server with the same name takes precedence; `/mcp` shows the override. Re-registering a name replaces the earlier registration; names owned by another extension, invalid names, and invalid configs throw.
- The built-in MCP support connects registered servers. If another extension replaced it, each registration is reported as an extension error. A replacement MCP extension reads servers with `pi.getMcpServers()` on `session_start` and handles the `mcp_servers_change` event for later changes.

## SDK wiring

SDK sessions do not load built-in extensions. Add `createCodemodeExtension()`, `createToolSearchExtension()`, and `createMcpExtension()` to the `extensionFactories` of `DefaultResourceLoader`. `codemode` and `tool_search` register inactive — enable them with `defaultTools` (`["+codemode", "+tool_search"]` keeps the other defaults) or let the MCP extension activate them (`codemode` for servers with `codemode` exposure, `tool_search` for `deferred`). The MCP extension connects its servers on `session_start`, so call `session.bindExtensions()`. See `examples/sdk/14-codemode-mcp.ts` in the Pi repo.
