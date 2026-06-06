#!/usr/bin/env bash
#
# Upload an already-converted GGUF model to GitHub Releases and update the
# model_manifest.json used by the Flutter app.
#
# Usage:
#   scripts/upload_gguf_model.sh <GGUF_FILE> <VERSION>
#
# Example:
#   scripts/upload_gguf_model.sh ./model.gguf v2
#   scripts/upload_gguf_model.sh ~/Downloads/model.gguf v2
#
# Optional environment variables:
#   MODEL_REPO=alkndoom/offline-translator-models
#   OUT_NAME=model.gguf
#   RELEASE_TITLE="model v2"
#   RELEASE_NOTES="Updated offline translator model."
#
set -euo pipefail

GGUF_INPUT="${1:?Usage: scripts/upload_gguf_model.sh <GGUF_FILE> <VERSION>}"
VERSION="${2:?Usage: scripts/upload_gguf_model.sh <GGUF_FILE> <VERSION>}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

MODEL_REPO="${MODEL_REPO:-alkndoom/offline-translator-models}"
OUT_NAME="${OUT_NAME:-model.gguf}"
RELEASE_TITLE="${RELEASE_TITLE:-model ${VERSION}}"
RELEASE_NOTES="${RELEASE_NOTES:-Updated offline translator model.}"
WORK_DIR="${WORK_DIR:-$(mktemp -d)}"

if [[ ! -f "$GGUF_INPUT" ]]; then
  echo "ERROR: GGUF file not found: $GGUF_INPUT"
  exit 1
fi

if [[ "$GGUF_INPUT" != *.gguf ]]; then
  echo "ERROR: expected a .gguf file: $GGUF_INPUT"
  exit 1
fi

if ! command -v gh >/dev/null 2>&1; then
  echo "ERROR: GitHub CLI 'gh' is required."
  echo "Install it and authenticate with: gh auth login"
  exit 1
fi

if ! gh auth status >/dev/null 2>&1; then
  echo "ERROR: GitHub CLI is not authenticated."
  echo "Run: gh auth login"
  exit 1
fi

UPLOAD_PATH="$WORK_DIR/$OUT_NAME"
cp "$GGUF_INPUT" "$UPLOAD_PATH"

MODEL_URL="https://github.com/${MODEL_REPO}/releases/download/${VERSION}/${OUT_NAME}"

echo "==> Uploading $UPLOAD_PATH to GitHub release $VERSION"
if gh release view "$VERSION" --repo "$MODEL_REPO" >/dev/null 2>&1; then
  gh release upload "$VERSION" "$UPLOAD_PATH" --repo "$MODEL_REPO" --clobber
else
  gh release create "$VERSION" "$UPLOAD_PATH" \
    --repo "$MODEL_REPO" \
    --title "$RELEASE_TITLE" \
    --notes "$RELEASE_NOTES"
fi

echo "==> Updating model manifest"
(
  cd "$REPO_ROOT"
  VERSION="$VERSION" MODEL_URL="$MODEL_URL" "$SCRIPT_DIR/write_model_manifest.sh"
)

echo ""
echo "==> Done"
echo "Model URL: $MODEL_URL"
