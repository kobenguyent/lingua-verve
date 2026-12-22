#!/usr/bin/env bash
set -euo pipefail

PORT="${1:-8000}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VENV_BIN="$SCRIPT_DIR/.venv/bin/mlx_audio.server"

if [ ! -x "$VENV_BIN" ]; then
  echo "Error: mlx-audio venv not found. Run setup in scripts/studio-audio/README.md first." >&2
  exit 1
fi

echo "Starting local Qwen3-TTS 1.7B Apple Silicon voice server on http://localhost:${PORT} ..."
echo "In LinguaVerve -> Voice & Accents -> Section 2 -> Local Neural TTS -> Qwen3-TTS 1.7B -> Save Voice."
exec "$VENV_BIN" --port "$PORT"
