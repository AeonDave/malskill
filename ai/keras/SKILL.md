---
name: keras
description: "Inspect Keras model structure, weights and inference contracts. Distinguish native Keras archives, legacy HDF5 models, weights-only checkpoints and TensorFlow SavedModel exports."
compatibility: "Keras 3 with a configured backend; h5py for HDF5 inspection; TensorFlow for SavedModel."
metadata:
  author: AeonDave
  version: "1.1"
---

# Keras artifact inspection

Identify the container before choosing a loader. Record the producer version when available, the installed Keras version and the active backend. For third-party artifacts, use `model-scanning` first and isolate any loading. `compile=False` skips compilation; `safe_mode=True` restricts unsafe lambda deserialization, not arbitrary behavior in custom code.

| Evidence | Next step |
|---|---|
| Native `.keras` ZIP or unpacked Keras directory | Inspect `metadata.json` and `config.json` without constructing objects. For a complete artifact use `keras.saving.load_model`. |
| HDF5 with a root `model_config` attribute | Legacy whole model. Check custom layer names before loading. |
| `.weights.h5` or sharded `.weights.json` plus its HDF5 shards | Recreate and build the matching architecture, then call `model.load_weights(path)` on the file or manifest. Missing `model_config` alone does not identify a Keras checkpoint. |
| Directory containing `saved_model.pb` | Load [SavedModel signatures](references/saved-model.md) for endpoint selection, invocation and Keras wrapping. Keras 3 `load_model` does not restore this export. |

## Inspect without constructing the model

For a native archive, inspect the declared graph and custom registrations before importing application code. For an unpacked directory read the same JSON files directly.

```python
import json
from zipfile import ZipFile

with ZipFile("model.keras") as archive:
    for name in ("config.json", "metadata.json"):
        if archive.namelist().count(name) != 1:
            raise ValueError(f"Missing or ambiguous member: {name}")
        if archive.getinfo(name).file_size > 8 * 1024**2:  # local inspection budget
            raise ValueError(f"Inspect large member separately: {name}")
    print(json.loads(archive.read("metadata.json")).get("keras_version"))
    root = json.loads(archive.read("config.json"))
print(root["class_name"], root.get("registered_name"))
for item in root["config"].get("layers", []):
    print(item["class_name"], item.get("registered_name"))
```

A subclass may serialize constructor arguments instead of a layer list. For HDF5, check `"model_config" in f.attrs` inside `with h5py.File(path, "r") as f:`. Dataset shapes are not a connectivity graph.

## Check a reconstructed model

```python
import keras

print(keras.__version__, keras.backend.backend())
model = keras.saving.load_model("model.keras", compile=False, safe_mode=True)
model.summary(expand_nested=True)
for weight in model.weights:
    print(weight.path, tuple(weight.shape), weight.dtype)
```

- For an unknown layer, resolve its serialized `registered_name` against the producer's implementation. Import the reviewed registration or pass a matching `custom_objects` mapping. Disabling safe mode does not provide missing definitions.
- Inspect variable metadata before copying arrays with `get_weights()`. For a weights-only restore, distinguish a complete load from `skip_mismatch=True`, which can leave initialized variables untouched.
- Replay a known input with the producer's preprocessing and `model(x, training=False)`. Compare output structure, shape, dtype and values to a saved result. A successful summary or a finite prediction alone does not establish parity.

[Whole-model loading](https://keras.io/api/models/model_saving_apis/model_saving_and_loading/) · [Serialization and custom objects](https://keras.io/guides/serialization_and_saving/) · [Weights and sharding](https://keras.io/api/models/model_saving_apis/weights_saving_and_loading/)
