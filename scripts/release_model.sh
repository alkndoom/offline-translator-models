#!/usr/bin/env bash
#
# End-to-end model release workflow:
#   1. Validate a Hugging Face model folder.
#   2. Convert + quantize it to GGUF using scripts/prepare_model.sh.
#   3. Upload model.gguf to a GitHub release.
#   4. Update model_manifest.json in the model repository.
#
# Usage:
#   scripts/release_model.sh <HF_MODEL_DIR_OR_SAFETENSORS_FILE> <VERSION>
#
# Example:
#   scripts/release_model.sh ~/models/offline-translator-merged v2
#   scripts/release_model.sh ~/models/offline-translator-merged/model.safetensors v2
#
# Optional environment variables:
#   MODEL_REPO=alkndoom/offline-translator-models
#   MODEL_REPO_DIR=~/Code/offline-translator-models
#   QUANT=Q4_K_M
#   OUT_NAME=model.gguf
#   RELEASE_TITLE="model v2"
#   RELEASE_NOTES="Updated offline translator model."
#
set -euo pipefail

INPUT="${1:?Usage: scripts/release_model.sh <HF_MODEL_DIR_OR_SAFETENSORS_FILE> <VERSION>}"
VERSION="${2:?Usage: scripts/release_model.sh <HF_MODEL_DIR_OR_SAFETENSORS_FILE> <VERSION>}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

MODEL_REPO="${MODEL_REPO:-alkndoom/offline-translator-models}"
MODEL_REPO_DIR="${MODEL_REPO_DIR:-$HOME/Code/offline-translator-models}"
QUANT="${QUANT:-Q4_K_M}"
OUT_NAME="${OUT_NAME:-model.gguf}"
RELEASE_TITLE="${RELEASE_TITLE:-model ${VERSION}}"
RELEASE_NOTES="${RELEASE_NOTES:-Updated offline translator model.}"
WORK_DIR="${WORK_DIR:-$APP_ROOT/build/model_release/$VERSION}"

if [[ -f "$INPUT" ]]; then
  if [[ "$INPUT" != *.safetensors ]]; then
    echo "ERROR: file input must be a .safetensors file."
    exit 1
  fi
  MODEL_DIR="$(cd "$(dirname "$INPUT")" && pwd)"
else
  MODEL_DIR="$(cd "$INPUT" && pwd)"
fi

echo "==> Model directory: $MODEL_DIR"

if [[ ! -f "$MODEL_DIR/config.json" ]]; then
  echo "ERROR: $MODEL_DIR/config.json not found."
  echo "A single model.safetensors file is not enough; keep it with the full Hugging Face model files."
  exit 1
fi

if ! compgen -G "$MODEL_DIR/*.safetensors" >/dev/null; then
  echo "ERROR: no .safetensors file found in $MODEL_DIR."
  exit 1
fi

if [[ ! -f "$MODEL_DIR/tokenizer.json" && ! -f "$MODEL_DIR/tokenizer.model" ]]; then
  echo "ERROR: tokenizer.json or tokenizer.model not found in $MODEL_DIR."
  exit 1
fi

if ! command -v gh >/dev/null 2>&1; then
  echo "ERROR: GitHub CLI 'gh' is required."
  echo "Install it and authenticate with: gh auth login"
  exit 1
fi

mkdir -p "$WORK_DIR"

echo "==> Converting + quantizing to GGUF ($QUANT)"
(
  cd "$WORK_DIR"
  LLAMA_CPP_DIR="$APP_ROOT/.llama.cpp" \
    "$SCRIPT_DIR/prepare_model.sh" "$MODEL_DIR" "$QUANT" "$OUT_NAME"
)

GGUF_PATH="$WORK_DIR/$OUT_NAME"
if [[ ! -f "$GGUF_PATH" ]]; then
  echo "ERROR: expected GGUF was not created: $GGUF_PATH"
  exit 1
fi

MODEL_URL="https://github.com/${MODEL_REPO}/releases/download/${VERSION}/${OUT_NAME}"

echo "==> Uploading $GGUF_PATH to GitHub release $VERSION"
if gh release view "$VERSION" --repo "$MODEL_REPO" >/dev/null 2>&1; then
  gh release upload "$VERSION" "$GGUF_PATH" --repo "$MODEL_REPO" --clobber
else
  gh release create "$VERSION" "$GGUF_PATH" \
    --repo "$MODEL_REPO" \
    --title "$RELEASE_TITLE" \
    --notes "$RELEASE_NOTES"
fi

echo "==> Ensuring local model repo clone exists: $MODEL_REPO_DIR"
if [[ ! -d "$MODEL_REPO_DIR/.git" ]]; then
  mkdir -p "$(dirname "$MODEL_REPO_DIR")"
  gh repo clone "$MODEL_REPO" "$MODEL_REPO_DIR"
fi

echo "==> Updating model manifest"
(
  cd "$MODEL_REPO_DIR"
  VERSION="$VERSION" MODEL_URL="$MODEL_URL" "$SCRIPT_DIR/write_model_manifest.sh"
)

echo ""
echo "==> Done"
echo "Model URL: $MODEL_URL"
echo "Manifest repo: $MODEL_REPO"
