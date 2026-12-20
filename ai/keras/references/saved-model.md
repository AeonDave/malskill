# Inspect a TensorFlow SavedModel

Use TensorFlow to inspect the exported call contract, not to infer the original Python class or training configuration. Run this in the artifact inspection environment.

```python
import tensorflow as tf

export = tf.saved_model.load("export")
for name, fn in export.signatures.items():
    print(name, fn.structured_input_signature, fn.structured_outputs)
```

Select the endpoint by its declared inputs and outputs. A Keras `model.export()` commonly exposes `serve`; another exporter may expose only `serving_default`. An empty signature map means no named signatures were exported, not that the object lacks callable attributes.

## Replay a named signature

For a single named dense tensor, use the actual argument key. Supply a fixture with the original batch axis, dtype and preprocessing. For multiple inputs, bind each name explicitly; do not flatten structured inputs just to make a call succeed.

```python
def replay(export, endpoint, sample):
    fn = export.signatures[endpoint]
    args, kwargs = fn.structured_input_signature
    if args or len(kwargs) != 1:
        raise ValueError("Expected one keyword input; inspect the signature")
    key, spec = next(iter(kwargs.items()))
    x = tf.convert_to_tensor(sample)
    if not isinstance(spec, tf.TensorSpec) or not spec.is_compatible_with(x):
        raise ValueError(f"Input does not match {key}: {spec}")
    return fn(**{key: x})
```

Preserve output keys. Compare each output to its corresponding reference, not the first dictionary value. An unknown dimension in a `TensorSpec` is not a request to reshape the sample.

## Use the export as a layer

On the TensorFlow backend, use `keras.layers.TFSMLayer("export", call_endpoint=endpoint)` if the endpoint takes one `inputs` argument, possibly a nested structure. Several separate tensor arguments need an adapter or a direct signature call. A distinct training endpoint must be named with `call_training_endpoint`; setting `training=True` cannot reconstruct a training branch that was never exported.

[TensorFlow SavedModel guide](https://www.tensorflow.org/guide/saved_model) · [Keras TFSMLayer contract](https://keras.io/api/layers/backend_specific_layers/tfsm_layer/)
