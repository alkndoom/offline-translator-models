# Offline Translator — GGUF model hosting

Offline translator Flutter app with an on-device GGUF language model.

## Model Release Workflow

If you already have a new `model.gguf`, use the GGUF upload helper:

```bash
scripts/upload_gguf_model.sh /path/to/model.gguf v2
```

This creates or updates the GitHub release asset and then updates
`model_manifest.json`.

If you have a new trained Hugging Face model, keep the full model directory
together. A standalone `model.safetensors` file is not enough; the GGUF
converter also needs files such as `config.json` and `tokenizer.json` or
`tokenizer.model`.

Run the release script with a version tag:

```bash
scripts/release_model.sh /path/to/hf_model_dir v2
```

You may also pass the safetensors file; the script will use its parent
directory:

```bash
scripts/release_model.sh /path/to/hf_model_dir/model.safetensors v2
```

The script performs the full release flow:

1. validates the Hugging Face model folder
2. converts and quantizes it to `model.gguf`
3. creates or updates the GitHub release in `alkndoom/offline-translator-models`
4. updates and pushes `model_manifest.json`

Useful overrides:

```bash
MODEL_REPO=alkndoom/offline-translator-models \
MODEL_REPO_DIR="$HOME/Code/offline-translator-models" \
QUANT=Q4_K_M \
scripts/release_model.sh /path/to/hf_model_dir v2
```

After the manifest version changes, installed apps download the new model on the
next model warm-up.
