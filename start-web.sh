#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PYTHON_BIN="$ROOT_DIR/.venv/bin/python"

if [[ ! -x "$PYTHON_BIN" ]]; then
  PYTHON_BIN="$(command -v python3)"
fi

# Kill background processes on exit
trap "kill 0" EXIT

echo "Starting Gateway Factory..."

# 1. Start Gateway API
echo "Starting gateway service API on port 8000..."
(cd "$ROOT_DIR/api" && "$PYTHON_BIN" main.py) &

# 2. Start Control UI
echo "Starting Control UI on port 3000..."
(cd "$ROOT_DIR/web" && npm run dev) &

wait
