# Mock at the lookup boundary

Patch the binding the caller resolves, not necessarily the defining module. For a module named `service`:

| Caller code | Patch target |
|---|---|
| `from client import fetch`, then `fetch(key)` | `service.fetch` |
| `import client`, then `client.fetch(key)` | `service.client.fetch` (also changes the shared module attribute) |
| `def run(fetch=client.fetch)` | Pass the fake explicitly; the default was bound at definition time |

For a stable callable, `patch(..., autospec=True)` catches incorrect signatures. It cannot verify the result contract. Use a small fake with state when behavior depends on a sequence of reads and writes. Configure `side_effect` to **raise** a failure; returning an exception object tests a different path.

## Async methods

A call creates an awaitable. A call-count assertion can pass when production code forgot to await it. Assert the awaited arguments and the observable result separately.

```python
import asyncio
from unittest.mock import AsyncMock

async def check_fetch(run):
    fetch = AsyncMock(return_value={"status": "ready"})
    result = await run(fetch, "job-7")
    fetch.assert_awaited_once_with("job-7")
    assert result == "ready"
```

Pass the async function under test to `await check_fetch(run)` in an async test or `asyncio.run(check_fetch(run))` from synchronous code without a running loop. For a synchronous factory returning an async context manager, mock the factory synchronously and configure the returned object's `__aenter__` and `__aexit__`.

[Where to patch](https://docs.python.org/3/library/unittest.mock.html#where-to-patch) · [AsyncMock assertions](https://docs.python.org/3/library/unittest.mock.html#unittest.mock.AsyncMock)
