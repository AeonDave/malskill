# Validate a saved embedding batch

For untrusted checkpoints, start with `model-scanning`; use `pytorch` for restricted checkpoint loading and format errors. The example expects a dense tensor saved directly by `torch.save`. For a dictionary, select the documented tensor key and retain the row-to-source mapping.

```python
import torch

def checked_batch(x, width):
    if not isinstance(x, torch.Tensor) or x.layout != torch.strided:
        raise TypeError("Expected a dense tensor")
    if x.ndim != 2 or x.shape[0] == 0 or x.shape[1] != width:
        raise ValueError(f"Expected nonempty [batch, {width}], got {tuple(x.shape)}")
    if not x.is_floating_point() or not torch.isfinite(x).all():
        raise ValueError("Expected finite floating-point embeddings")
    return x

raw = torch.load("embeddings.pt", map_location="cpu", weights_only=True)
```

Use the selected corrector from the parent workflow. For an ordinary single-device model, check the width against its [inversion model](https://github.com/jxmorris12/vec2text/blob/master/vec2text/models/inversion.py), then move a small batch to that model's device. The example assumes a float32 model.

```python
import vec2text

model = corrector.inversion_trainer.model
batch = checked_batch(raw, model.embedder_dim)
probe = batch[:2].to(device=model.device, dtype=torch.float32)
if not torch.isfinite(probe).all():
    raise ValueError("Values overflowed during conversion to float32")
texts = vec2text.invert_embeddings(embeddings=probe, corrector=corrector, num_steps=2)
if len(texts) != len(probe):
    raise ValueError("Candidate count does not match probe rows")
```

- A single vector needs a batch axis only if it represents one sentence. A rank-three tensor may contain token states; reproduce the original pooling and mask rather than flattening it.
- Do not silently pad, slice, normalize or cast quantized codes to force a match. Recover the producer's transform or report the incompatibility.
- If the known-text control succeeds but stored vectors fail, export that same control through the storage pipeline. Compare the vectors before and after the round trip, including order and scale, before changing generation settings.
