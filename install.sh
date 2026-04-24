#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VENV_DIR="$ROOT_DIR/.venv"
PYTHON_BIN="${PYTHON_BIN:-python3}"
RUN_ONBOARD=1
INSTALL_DAEMON=0

usage() {
  cat <<'EOF'
Usage: ./install.sh [--no-onboard] [--install-daemon]

Bootstraps Gateway Factory locally:
  - creates .venv
  - installs API dependencies
  - installs Control UI dependencies
  - optionally launches CLI onboarding
  - optionally installs the per-user gateway daemon
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --no-onboard)
      RUN_ONBOARD=0
      shift
      ;;
    --install-daemon)
      INSTALL_DAEMON=1
      shift
      ;;
    --help|-h)
      usage
      exit 0
      ;;
    *)
      echo "Unknown argument: $1" >&2
      usage
      exit 1
      ;;
  esac
done

require_command() {
  if ! command -v "$1" >/dev/null 2>&1; then
    echo "Missing required command: $1" >&2
    exit 1
  fi
}

echo "Bootstrapping Gateway Factory..."

require_command "$PYTHON_BIN"
require_command npm

if [[ ! -d "$VENV_DIR" ]]; then
  echo "Creating virtual environment at $VENV_DIR"
  "$PYTHON_BIN" -m venv "$VENV_DIR"
fi

echo "Installing API dependencies"
"$VENV_DIR/bin/python" -m pip install --upgrade pip
"$VENV_DIR/bin/python" -m pip install -r "$ROOT_DIR/api/requirements.txt"

echo "Installing Control UI dependencies"
(cd "$ROOT_DIR/web" && npm install)

chmod +x "$ROOT_DIR/start-web.sh"
chmod +x "$ROOT_DIR/gateway_cli.py"

echo
echo "Install complete."
echo "Run the stack with: ./start-web.sh"
echo "Open the dashboard with: python3 gateway_cli.py dashboard"

if [[ "$RUN_ONBOARD" -eq 1 ]]; then
  echo
  echo "Launching onboarding..."
  "$VENV_DIR/bin/python" "$ROOT_DIR/gateway_cli.py" onboard
fi

if [[ "$INSTALL_DAEMON" -eq 1 ]]; then
  echo
  echo "Installing per-user daemon..."
  "$VENV_DIR/bin/python" "$ROOT_DIR/gateway_cli.py" gateway install
fi
