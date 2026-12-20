# Tavily search with LangChain

Install `langchain-tavily` alongside the application's locked LangChain packages. Supply `TAVILY_API_KEY` through the process environment. A chat provider is unnecessary for a direct retrieval test; a model-backed agent also needs its own integration and credentials.

```python
from langchain_tavily import TavilySearch

search = TavilySearch(max_results=5, topic="general", search_depth="basic",
                      include_raw_content=False, include_answer=False,
                      handle_tool_error=False)

def retrieve(query: str):
    response = search.invoke({"query": query})
    if isinstance(response, dict) and "error" in response:
        raise RuntimeError("Search provider failed; check the provider error separately")
    if not isinstance(response, dict) or not isinstance(response.get("results"), list):
        raise ValueError("Search did not return a result list")
    return [(row["url"], row["content"]) for row in response["results"]]
```

To make search available to an agent, pass this instance in `create_agent(model=model, tools=[search])` with a configured tool-calling model. Direct invocation and a model-issued tool call have different envelopes; inspect the returned tool message when debugging an agent.

- In `langchain-tavily` 0.2.18, empty or missing results raise `ToolException` inside the tool. With the default error handler, direct invocation can return a string instead. Here `handle_tool_error=False` propagates the exception. Other failures can arrive as an `error` mapping. Neither a failed request nor a no-results response refutes a claim.
- Use `include_domains` or `exclude_domains` to constrain sources. Check the installed tool's public argument schema before expecting an agent to override constructor defaults.
- Increase depth when coverage is inadequate. Limit both result count and bytes passed downstream. Verify the decisive claim in the original document; generated summaries and repeated snippets are not independent sources.

[LangChain integration](https://docs.langchain.com/oss/python/integrations/tools/tavily_search) · [Tavily search parameters](https://docs.tavily.com/documentation/api-reference/endpoint/search)
