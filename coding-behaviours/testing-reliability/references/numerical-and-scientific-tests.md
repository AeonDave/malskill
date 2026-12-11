# Testing numerical and scientific code

Load when an approximation test fails, when changing a numerical baseline or when a stochastic test passes and fails on different runs.

## Choose a failure the test can distinguish

- Start from the claimed output, its units, its domain and the accuracy a caller needs. Pick a small analytic case with an independently known answer. Pair it with a difficult input that could expose the defect in question, such as a nearly singular system, a zero crossing or values spanning different magnitudes.
- If the full answer is unavailable, choose a relation with a provable prediction. For a linear transform, compare the result on a sum with the sum of the separate results. For a conservative discretization, check the conserved total as well as a local quantity where a compensating error could hide. Two wrappers around the same kernel share its defects.
- To test convergence order, refine the step or mesh and compare successive errors against a known solution or a separately justified estimator. Record the observed rate across several resolutions. Roundoff, nonsmooth inputs and solver tolerances can flatten the curve before the expected rate appears.
- For a model fit, reserve observations appropriate to the intended prediction and compare them with a stated error metric. Numerical agreement with a solver verifies the calculation on the tested inputs. Assess agreement with measurements separately.

## Choose the reference and the scale

Require matching shapes and the intended dtype when those are part of the interface. Check finiteness or an explicit mask of expected nonfinite positions before tolerances. An average can hide a single catastrophic component. Use a componentwise or maximum error check at the outputs whose failure matters.

| Comparator | Bound for finite inputs | Default behavior that changes the verdict |
|---|---|---|
| `math.isclose(a, b)` | max(abs_tol, rel_tol × max(absolute magnitudes of a and b)) | Symmetric. Relative tolerance 1e-9, absolute tolerance zero. |
| `numpy.allclose(actual, expected)` | atol + rtol × abs(expected) | Broadcasting is allowed. Defaults are 1e-8 absolute and 1e-5 relative. Paired NaNs fail. |
| `numpy.testing.assert_allclose(actual, expected)` | atol + rtol × abs(expected) | Defaults are zero absolute and 1e-7 relative. Paired NaNs pass by default. Check shape explicitly if accepting a scalar could mask a shape error. |
| `actual == pytest.approx(expected)` | max(abs tolerance, rel tolerance × abs(expected)) | Expected value sets the relative scale. Defaults are 1e-12 absolute and 1e-6 relative. Supplying only an absolute tolerance switches off the default relative test. |

For a quantity that can approach zero, derive an absolute allowance in its units. Elsewhere derive a relative allowance from conditioning, input uncertainty and the accuracy promised by the algorithm. Document the independent derivation or calibrated bound. Check the threshold against a deliberately unacceptable perturbation before accepting it.

```python
import pytest

# At relative tolerance 1/2, a reference of 2 permits an error of 1.
assert 1.0 == pytest.approx(2.0, rel=0.5, abs=0)
assert not (2.0 == pytest.approx(1.0, rel=0.5, abs=0))
```

[Python scalar comparison](https://docs.python.org/3/library/math.html#math.isclose) · [NumPy allclose](https://numpy.org/doc/stable/reference/generated/numpy.allclose.html) · [NumPy array assertion](https://numpy.org/doc/stable/reference/generated/numpy.testing.assert_allclose.html) · [pytest approx](https://docs.pytest.org/en/stable/reference/reference.html#pytest-approx)

## Reproduce the discrepancy

Save the smallest failing input and expected result. If the input must be regenerated, capture the generator state immediately before the draw, or record the seed and preceding sequence of calls. Include the generator implementation and any precision, solver, hardware or parallel settings that affect replay. To test a distribution, choose a sample size and a rejection rule with a stated false-alarm probability, including repeated comparisons where relevant. [NumPy stream compatibility](https://numpy.org/doc/stable/reference/random/compatibility.html)

When a baseline moves, retain both outputs and locate the first stage where observed error exceeds the justified budget. Check a reduced case with a higher-precision or independently derived oracle before updating a fixture. Record the error and the regime covered by the new expectation.

Topic source: [SkillDB numerical testing](https://skilldb.dev/skills/mathematics-skills/testing-numerical-code).
