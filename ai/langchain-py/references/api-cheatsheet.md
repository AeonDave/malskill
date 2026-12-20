# Agent API contracts

## Construct and invoke

```python
from langchain.agents import create_agent

def ask(model, tools, question):
    agent = create_agent(model=model, tools=tools, system_prompt="Answer from available evidence.")
    return agent.invoke({"messages": [{"role": "user", "content": question}]})
```

- A model identifier selects an integration; a configured chat model instance preserves caller-specific settings. A tool-calling agent needs a model supporting tool binding.
- For `@tool`, provide typed arguments and a docstring or explicit description. Inspect `tool_instance.args` for the public schema. Inject `runtime: ToolRuntime` rather than exposing state as a model-supplied argument.
- Read a completed text reply from the final AI message. With `response_format`, read `result["structured_response"]` instead of parsing text. Passing a schema lets LangChain choose a strategy; verify native structured output or tool calling against the provider. Handle interrupts and tool errors before claiming a final answer.

## ToolRuntime and Command

| Need | Use |
|---|---|
| Read conversation state | `runtime.state`; return `Command(update=...)` to change declared fields |
| Request-specific dependencies | `runtime.context` with the agent's `context_schema` |
| Persistence across threads | Configured `runtime.store`; it can be absent |
| Pair a tool result with a model call | `runtime.tool_call_id` on a `ToolMessage` |
| Emit progress without modifying state | `runtime.stream_writer` with a matching custom stream consumer |
| Continue a paused graph | `Command(resume=value)` with the original checkpoint configuration, not a new user message |

[create_agent](https://reference.langchain.com/python/langchain/agents/factory/create_agent) · [Tools](https://docs.langchain.com/oss/python/langchain/tools) · [Structured output](https://docs.langchain.com/oss/python/langchain/structured-output)
