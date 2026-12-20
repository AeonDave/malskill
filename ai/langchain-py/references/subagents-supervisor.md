# Supervisor with specialist tools

Use this pattern when the supervisor owns the final conversation. Pass already configured specialist agents into the wrapper; their tools and provider configuration stay local. The example expects plain text answers, not structured output or an interrupt protocol.

```python
from langchain.agents import create_agent
from langchain.messages import AIMessage
from langchain.tools import tool

def build_supervisor(model, calendar_agent, policy_agent):
    def answer(agent, request):
        result = agent.invoke({"messages": [{"role": "user", "content": request}]})
        messages = result.get("messages", [])
        last = messages[-1] if messages else None
        if result.get("__interrupt__") or not isinstance(last, AIMessage):
            raise ValueError("Specialist did not return a final AI message")
        if last.tool_calls or last.invalid_tool_calls or not last.text.strip():
            raise ValueError("Specialist result is incomplete")
        return last.text

    @tool
    def availability(request: str) -> str:
        """Return available calendar slots for the requested interval."""
        return answer(calendar_agent, request)

    @tool
    def booking_policy(request: str) -> str:
        """Return the booking rules relevant to this request."""
        return answer(policy_agent, request)

    return create_agent(model, tools=[availability, booking_policy],
                        system_prompt="Compare available slots against booking rules.")
```

A fresh message list does not clear a specialist's persisted history. For independent tasks use per-invocation state. When retaining history, isolate conversation IDs and test parallel calls for accidental cross-talk. Return only the result and supporting evidence. If the consumer expects fields, use a structured response instead of extracting prose.

## Interrupted or retried work

When using interrupts, propagate the interruption instead of treating a partial transcript as an answer. Configure checkpointing on the parent and check the nested graph's persistence mode. Resume the same thread with `Command(resume=...)`. The interrupted node can restart from its beginning; make writes idempotent and verify one effect across a pause, resume and retry.

[Subagents](https://docs.langchain.com/oss/python/langchain/multi-agent/subagents) · [Subgraph persistence](https://docs.langchain.com/oss/python/langgraph/use-subgraphs) · [Interrupt replay](https://docs.langchain.com/oss/python/langgraph/interrupts)
