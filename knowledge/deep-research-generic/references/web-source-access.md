# Getting usable evidence from a web source

Identify what would count as a successful read. It might be a particular release, a row with its column headings, an expanded reply, or a selected date range. An HTTP success, page title, or plausible summary can accompany the wrong view.

| What is missing? | Choose an available tool that can return it |
|---|---|
| An original source for a claim | Use Tavily Search, Exa search, host web search, or the publisher's index. Follow the result to the original. If another provider returns the same article, it adds a retrieval path but no independent corroboration. |
| The passage at a known URL | Prefer the source's native connector or direct fetch for raw files, versioned documents and structured records. Tavily Extract or Exa fetch/contents can return readable text. Check the returned URL, revision and section. If a reader signals truncation, continue from its reported cursor or offset when the missing passage matters. |
| Several relevant pages in the same documentation set | Use the official index or sitemap. If available, Tavily Map can locate pages and a bounded crawl can read a relevant subtree. Restrict paths and versions so archived and current instructions stay distinguishable. |
| Data behind a filter, tab, expander or pagination | Prefer a published export if it represents the same view. Otherwise use Playwright, BladeBro or the host's equivalent to inspect the rendered page, apply the needed control, and verify the resulting heading, filter, row or page marker. Clicking a control alone proves nothing about the returned data. |
| The actual view when automation is unavailable or shows a different state | Open the source in the browser directly. If the user refers to a particular tab, read that tab with its current filters or selection. Record the final URL and meaningful view state. For a chart, scan or image-only table, inspect the rendered figure or PDF page with its axes, units, headers and footnotes. |

Treat query-ranked extracts and search highlights as selected passages. Check a qualification against the original section and footnotes. A claim that a term is absent from a document requires coverage of the full text. A cursor can continue sequential text. Repeating a ranked extract can return the same selection.

Use the tools exposed in the current host and their actual schemas. If a provider offers a research job and several independent subquestions justify it, give it the scope and evidence needed. Inspect the sources behind its synthesis. An asynchronous job with a run ID can be resumed through its status tool when available.

If a returned page is an app shell, login screen or default view, identify the missing evidence before switching methods. A public search service cannot inherit the state of a supplied browser tab. When the relevant view remains inaccessible, report the gap and what the accessible material does establish. Cite the original URL and passage or view locator.
