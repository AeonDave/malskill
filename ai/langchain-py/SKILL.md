---
name: langchain-py
description: "Build, migrate or debug Python LangChain agents and LangGraph workflows: tools, middleware, state, handoffs, structured outputs and Tavily integration."
license: MIT
compatibility: "Python 3.11+; LangChain 1.x and its compatible LangGraph release. Examples checked with 1.5.0 / 1.2.12 and 1.7.0 / 1.3.5. Provider integrations are separate packages."
metadata:
  author: AeonDave
  version: "1.3"
---

# LangChain Python

Start with the project lockfile and the provider's actual capabilities. Do not infer the installed graph, core or provider versions from the top-level `langchain` package. For old snippets or import failures use [version and migration checks](references/version-scope.md).

## Select the boundary

- For one tool-calling loop use `langchain.agents.create_agent`. Define the model, available tools and expected output before adding middleware. For schema, state and tool result contracts use the [API reference](references/api-cheatsheet.md).
- For a choice between routing, parallel work, specialized context and direct conversation transfer, use [multi-agent patterns](references/multi-agent-patterns.md).
- If one coordinator owns the answer and delegates independent tasks, load [supervisor tools](references/subagents-supervisor.md). If a transition changes who handles the next turn, load [handoffs and Command](references/handoffs-and-command.md).
- For web retrieval, load [Tavily integration](references/tavily-integration.md) to separate search parameters, result limits and provider setup.

## Keep state explicit

Use the graph state for evolving conversation data, invocation context for dependencies and a store for data shared across threads. Register custom state fields in the schema. A tool can return a `Command` update; changing a local variable inside the tool does not update the graph. Use middleware to select prompts or tools from the resulting state.

For an independent request, pass a fresh message list. For continuation, either pass the needed history explicitly or use a checkpointer and stable `configurable.thread_id`. With a checkpointer, send only the new turn. A new thread ID must not inherit the previous conversation. Use durable storage for restart recovery.

## Verify the interaction

Run a scripted model before paying for provider calls. Check tool registration, argument schema, message pairing, the next node or prompt, and the final output field. Exercise a rejected input and a second independent thread. A successful graph compile does not prove a provider supports the requested tool or output schema.
