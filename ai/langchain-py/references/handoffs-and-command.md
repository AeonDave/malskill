# State transitions and handoffs

Use one agent when a state change only needs to alter the next model request. The tool below records the transition. The middleware consumes it; the state key alone does not dispatch another agent.

```python
from typing import NotRequired
from langchain.agents import AgentState, create_agent
from langchain.agents.middleware import ModelRequest, dynamic_prompt
from langchain.messages import ToolMessage
from langchain.tools import ToolRuntime, tool
from langgraph.types import Command

class SupportState(AgentState):
    active_agent: NotRequired[str]

@tool
def transfer_to_sales(runtime: ToolRuntime) -> Command:
    """Switch the conversation to sales for a product or pricing question."""
    return Command(update={
        "active_agent": "sales",
        "messages": [ToolMessage(content="Sales selected", tool_call_id=runtime.tool_call_id)],
    })

@dynamic_prompt
def role_prompt(request: ModelRequest) -> str:
    if request.state.get("active_agent") == "sales":
        return "Handle product and pricing questions."
    return "Triage support requests. Transfer product questions to sales."

def build_support(model, checkpointer=None):
    return create_agent(model, tools=[transfer_to_sales], middleware=[role_prompt],
                        state_schema=SupportState, checkpointer=checkpointer)
```

Verify the first prompt, the returned `active_agent` and the next prompt. With a checkpointer, use the same thread for the follow-up and a new thread as a negative control. A prompt change does not restrict tool access; filter the tool list separately when capabilities differ by stage.

## Moving between graph nodes

- Use `Command(goto=...)` for a node in the current graph and `graph=Command.PARENT` only for a destination in the immediate parent. Static outgoing edges still run alongside a dynamic jump. Choose one routing mechanism per transition.
- Inside the same message history, append the matching `ToolMessage`; the triggering `AIMessage` is already there. In a new history, transfer a complete call/result exchange or a standalone summary. A message requesting several tools needs a result for each call ID before the next model turn.
- If parallel tools can set different destinations, resolve the conflict before dispatch rather than letting parallel updates compete for a single state field.

[Handoffs](https://docs.langchain.com/oss/python/langchain/multi-agent/handoffs) · [Graph routing](https://docs.langchain.com/oss/python/langgraph/graph-api) · [Tool state updates](https://docs.langchain.com/oss/python/langchain/tools)
