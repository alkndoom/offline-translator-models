#!/usr/bin/env bash
#
# Create/update model_manifest.json in the model-hosting GitHub repo, then
# optionally commit and push it.
#
# Run this script from inside the offline-translator-models repository:
#
#   ../offline_translator/scripts/write_model_manifest.sh
#
# Defaults target:
#   https://github.com/alkndoom/offline-translator-models/releases/download/v1/model.gguf
#
# Override when publishing a new model:
#
#   VERSION=v2 ./scripts/write_model_manifest.sh
#   VERSION=v2 MODEL_URL=https://github.com/alkndoom/offline-translator-models/releases/download/v2/model.gguf ./scripts/write_model_manifest.sh
#
set -euo pipefail

VERSION="${VERSION:-v1}"
MODEL_URL="${MODEL_URL:-https://github.com/alkndoom/offline-translator-models/releases/download/${VERSION}/model.gguf}"
MANIFEST_PATH="${MANIFEST_PATH:-model_manifest.json}"
COMMIT="${COMMIT:-1}"
PUSH="${PUSH:-1}"

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  echo "ERROR: run this inside the offline-translator-models git repository."
  exit 1
fi

remote_url="$(git remote get-url origin 2>/dev/null || true)"
if [[ "$remote_url" != *"offline-translator-models"* ]]; then
  echo "ERROR: this does not look like the offline-translator-models repository."
  echo "origin: ${remote_url:-<missing>}"
  exit 1
fi

cat > "$MANIFEST_PATH" <<JSON
{
  "version": "$VERSION",
  "url": "$MODEL_URL"
}
JSON

echo "Wrote $MANIFEST_PATH:"
cat "$MANIFEST_PATH"

if [[ "$COMMIT" != "1" ]]; then
  echo "Skipping commit because COMMIT=$COMMIT."
  exit 0
fi

git add "$MANIFEST_PATH"

if git diff --cached --quiet; then
  echo "No manifest changes to commit."
else
  git commit -m "Update model manifest to ${VERSION}"
fi

if [[ "$PUSH" != "1" ]]; then
  echo "Skipping push because PUSH=$PUSH."
  exit 0
fi

current_branch="$(git branch --show-current)"
if [[ -z "$current_branch" ]]; then
  echo "ERROR: could not determine current branch."
  exit 1
fi

git push origin "$current_branch"
