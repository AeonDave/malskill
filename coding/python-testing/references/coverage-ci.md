# Coverage and CI

Run against the changed package and use the missed branches to identify untested outcomes:

```bash
pytest --cov=mypkg --cov-branch --cov-report=term-missing
```

- For a missing branch that can affect a caller, extend a test with an input that reaches it and assert the resulting value, error or state. A covered branch can still have a weak assertion.
- Use the repository's configured coverage floor, exclusions and CI checks. Review the reason for an exclusion before changing the denominator or threshold. [pytest-cov configuration](https://pytest-cov.readthedocs.io/en/latest/config.html)
