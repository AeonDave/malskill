# Version and migration checks

Inspect the interpreter that actually runs the application. In a notebook, use the kernel's interpreter, not a separate shell environment.

```python
import sys
from importlib.metadata import PackageNotFoundError, version

print(sys.executable, sys.version)
for package in ("langchain", "langchain-core", "langgraph", "langgraph-prebuilt",
                "langchain-openai", "langchain-tavily"):
    try:
        print(package, version(package))
    except PackageNotFoundError:
        print(package, "not installed")
```

Resolve LangGraph with LangChain, not as an independent minimum. For example, [LangChain 1.5.0](https://pypi.org/pypi/langchain/1.5.0/json) requires `langgraph>=1.2.12,<1.3.0`, whereas [1.7.0](https://pypi.org/pypi/langchain/1.7.0/json) requires `>=1.3.2,<1.4.0`. Check `Requires-Dist` for the installed release.

Check the lockfile and run `python -m pip check` (or `uv pip check --python <interpreter>` for a uv environment without pip) before changing pins. Provider packages are optional unless the selected model or tool needs them.

## Migrating to 1.x

| Starting point | Replacement and verification |
|---|---|
| `langgraph.prebuilt.create_react_agent` | Use `langchain.agents.create_agent` for standard loops. The [factory deprecation](https://docs.langchain.com/oss/python/migrate/langgraph-v1) does not make every `langgraph.prebuilt` import obsolete. For a custom graph keep explicit nodes where needed. |
| Static `prompt=` or a prompt callback | Use `system_prompt=` for a constant and `@dynamic_prompt` middleware for state-dependent instructions. Inspect the next model input after a transition. |
| `AgentExecutor`, legacy chains and memory classes | Check `langchain-classic` for the legacy implementation. Migrate the state and result contract, not just imports. A chat model can accept a string; an agent normally takes `{"messages": [...]}` and returns state. |
| Dataclass or Pydantic agent state | Extend `AgentState` with typed keys. Keep the tool argument schema and structured response schema separate. |
| Stream consumer hard-coded to an old node name | Inspect events from the installed graph and selected stream mode. Verify model chunks, tool results and completion separately. |

Do not assume a minor feature exists throughout 1.x. Inspect the installed signature and the matching [release notes](https://docs.langchain.com/oss/python/releases/changelog) before relying on optional middleware, checkpoint formats or streaming modes. For the complete migration mapping see [LangChain v1](https://docs.langchain.com/oss/python/migrate/langchain-v1).
