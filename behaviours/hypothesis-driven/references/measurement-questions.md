# When a benchmark changes direction

Which decision does the number support? The experience of the current population and a comparison of two implementations on the same workload may require different weights.

| Request class | Earlier count | Earlier mean | Later count | Later mean |
|---|---:|---:|---:|---:|
| Short | 90 | 10 ms | 10 | 8 ms |
| Long | 10 | 100 ms | 90 | 80 ms |

The observed mean rose from 19 to 72.8 ms. Both classes became faster on average. At the earlier workload mix, the later class means give 15.2 ms. Use 72.8 ms to describe the later sample. Use the common mix to compare class means under the same weighting. Attributing the difference to an implementation change still requires comparable conditions within each class.

Before commissioning another run, ask whether the existing records contain the class counts, comparable timing boundaries and outcomes for discarded or timed-out requests. If only a grand mean survives, multiple class histories fit it. Recollect the missing split when it could change the decision. For serving-specific queueing and latency boundaries, use the [measurement reference](../../../ai/inference-optimization/references/measurement.md).
