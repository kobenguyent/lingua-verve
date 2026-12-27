#!/usr/bin/env bash
set -euo pipefail

TAG="${1:-studio-audio-v1}"
OUT_DIR="dist-audio"

if ! command -v gh >/dev/null 2>&1; then
  echo "Error: GitHub CLI (gh) is required. Install via: brew install gh" >&2
  exit 1
fi

if [ ! -f "$OUT_DIR/studio-audio-index.json" ]; then
  echo "Error: $OUT_DIR/studio-audio-index.json not found. Run generate_packs.py first." >&2
  exit 1
fi

ASSETS=("$OUT_DIR/studio-audio-index.json")
for f in "$OUT_DIR"/studio-audio-*.zip; do
  [ -f "$f" ] && ASSETS+=("$f")
done

if [ "${#ASSETS[@]}" -lt 2 ]; then
  echo "Error: No studio-audio-*.zip packs found in $OUT_DIR." >&2
  exit 1
fi

echo "Publishing ${#ASSETS[@]} asset(s) to GitHub Release tag '$TAG'..."
if gh release view "$TAG" >/dev/null 2>&1; then
  gh release upload "$TAG" "${ASSETS[@]}" --clobber
else
  gh release create "$TAG" "${ASSETS[@]}" \
    --latest=false \
    --title "Studio Audio Packs ($TAG)" \
    --notes "Free, open-source offline MP3 voice packs (German, French, English, Japanese) mastered at -16 LUFS, 96 kbps mono 24 kHz."
fi

echo "Done! Release ready at tag '$TAG'."
