---
name: vec2text
description: "Evaluate approximate text reconstruction from sentence embeddings with vec2text. Use for embedding privacy tests, corrector compatibility and comparisons against known text."
compatibility: "Python 3.10+ for these examples, PyTorch and the vec2text model stack. Pretrained correctors require matching model artifacts; API-backed embedding may require network access."
metadata:
  author: AeonDave
  version: "1.1"
---

# Evaluate embedding reconstruction

Identify the encoder, model revision, pooling, normalization, truncation and any projection applied to the stored vectors. Equal vector width does not identify the encoder. If provenance is missing, label results as hypotheses under the chosen encoder.

The [upstream API](https://github.com/jxmorris12/vec2text/blob/master/vec2text/api.py) and [release 0.0.13](https://pypi.org/project/vec2text/0.0.13/) expose `gtr-base` and `text-embedding-ada-002` through `load_pretrained_corrector`. These are aliases, not arbitrary Hugging Face model IDs. An API-backed embedder can send text to the provider during re-embedding; use a local encoder for a self-contained control.

## Establish a known-text control

```python
import vec2text

corrector = vec2text.load_pretrained_corrector("gtr-base")
samples = ["The red box contains 17 cards.", "The blue box contains 71 cards."]
baseline = vec2text.invert_strings(samples, corrector=corrector)
refined = vec2text.invert_strings(
    samples, corrector=corrector, num_steps=2, sequence_beam_width=2
)
for source, first, candidate in zip(samples, baseline, refined, strict=True):
    print(source, first, candidate, candidate == source)
```

- With `num_steps=None` leave `sequence_beam_width=0`. The implementation rejects a nonzero beam without refinement. Compare steps at fixed width before increasing beam memory.
- `invert_strings` embeds its own inputs and truncates tokenization at 128 tokens in this API. A passing control does not validate the pipeline that produced a saved tensor.
- For a stored batch, load [saved embeddings](references/saved-embeddings.md) to check the tensor contract and isolate preprocessing or device mismatches.

## Interpret the result

Compare exact matches and preservation of critical fields separately. Swapping the two numbers above can preserve the topic while changing both facts. Keep original row IDs and count failed rows in the evaluation denominator. Record encoder and corrector revisions, generation parameters and any text normalization used in scoring.

Without reference text, similarity after re-embedding measures consistency with the encoder, not uniqueness or recovery of the original wording. More refinement is not evidence of better recovery.
