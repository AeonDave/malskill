# Select an orchestration pattern

Start with a single agent and a representative failing case. Identify whether the problem is excess context, routing ambiguity, independent work or a required execution order.

| Constraint | Pattern | Check |
|---|---|---|
| Same tools and conversation, different domain instructions | Load a skill or select context in middleware | Only relevant context appears in the next request |
| One owner synthesizes independent specialist results | [Supervisor and subagents](subagents-supervisor.md) | Each specialist receives a bounded task and returns evidence, not its whole trace |
| The next user turn belongs to a different stage | [Handoff](handoffs-and-command.md) | The next turn uses the new state; unrelated threads do not |
| A request can be classified once and split | Router with explicit fan-out and merge | Handle zero matches, partial failure, duplicates and incompatible answers |
| Order, retries or joins are part of the application contract | Explicit LangGraph nodes and edges | Replay a failed node without repeating committed effects |

For parallel branches, define how simultaneous writes merge. A list reducer can accumulate results; it cannot resolve conflicting decisions. Keep branch IDs and sort by an explicit key if presentation order matters. Bound fan-out against provider concurrency and the combined token budget.

Compare the same cases across designs: end-to-end latency, model calls, input tokens and task correctness. A router adds classification work; independent branches can reduce elapsed time without reducing total cost.

[Multi-agent patterns](https://docs.langchain.com/oss/python/langchain/multi-agent) · [Parallel graph updates](https://docs.langchain.com/oss/python/langgraph/errors/INVALID_CONCURRENT_GRAPH_UPDATE)
