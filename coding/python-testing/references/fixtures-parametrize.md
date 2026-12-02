# Fixtures and parametrization

## Fixtures

Use fixtures to share setup, not to hide logic.

```python
import pytest

@pytest.fixture
def sample_user():
    return {"id": 1, "name": "Alice"}
```

### Cleanup

Prefer `yield` fixtures for teardown.

```python
@pytest.fixture
def tmp_file(tmp_path):
    p = tmp_path / "x.txt"
    p.write_text("hi")
    yield p
    # tmp_path is cleaned up automatically
```

## Parametrization

```python
@pytest.mark.parametrize(
    "attempts,want",
    [pytest.param(2, True, id="final-retry"), pytest.param(3, False, id="exhausted")],
)
def test_retry_limit(attempts, want):
    assert should_retry(attempts=attempts, limit=3) is want
```

## Fixture scope rules

- `function` (default): New fixture per test; safest.
- `module`: Shared across tests in one file; risky if state carries over.
- `session`: Shared across entire test run; only for truly stateless setup (config, temporary directories).

## Anti-patterns

- **Cartesian products**: Stacked `parametrize` decorators run every combination. Use explicit rows for meaningful pairs and name edge cases with `pytest.param(..., id="...")`. Cross dimensions when their interaction can change the outcome.
- **Fixture interdependencies**: Fixtures that depend on other fixtures can create hidden coupling.
- **Mixing test setup and fixture setup**: Use fixtures for dependencies; test code for scenario setup.

## References

- https://docs.pytest.org/en/stable/how-to/fixtures.html
