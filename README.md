# Gateway Factory

This repo now implements an OpenClaw-inspired operating model for a local or remote AI gateway:

- A Gateway service API.
- A browser-based Control UI.
- CLI onboarding and workspace bootstrapping.
- Generated daemon definitions for macOS, Linux, and Windows.
- Explicit configuration for models, tools, sandbox, channels, and plugins.

The design direction follows these OpenClaw references:

- Onboarding (CLI): https://docs.openclaw.ai/start/wizard
- Agent bootstrapping: https://docs.openclaw.ai/start/bootstrapping
- Docker: https://docs.openclaw.ai/install/docker
- Repository: https://github.com/openclaw/openclaw

## Local Run

```bash
./install.sh
./start-web.sh
```

Then open `http://127.0.0.1:3000`.

To skip the interactive onboarding during install:

```bash
./install.sh --no-onboard
```

To install the daemon as part of setup:

```bash
./install.sh --install-daemon
```

## CLI Flow

```bash
python3 gateway_cli.py onboard
python3 gateway_cli.py configure
python3 gateway_cli.py bootstrap
python3 gateway_cli.py gateway status
python3 gateway_cli.py gateway preview
python3 gateway_cli.py gateway install
python3 gateway_cli.py gateway uninstall
python3 gateway_cli.py dashboard
python3 gateway_cli.py docker up
python3 gateway_cli.py docker down
```

## Docker

```bash
docker compose up --build
```

This starts:

- `gateway-service` on port `8000`
- `control-ui` on port `3000`

## What Gets Written

- Gateway config: `api/gateway-config.json`
- Seeded workspace files:
  - `AGENTS.md`
  - `BOOTSTRAP.md`
  - `IDENTITY.md`
  - `USER.md`
  - `SOUL.md`
- Generated daemon previews:
  - `api/generated-daemons/com.gatewayfactory.gateway.plist`
  - `api/generated-daemons/gateway-factory.service`
  - `api/generated-daemons/gateway-factory-task.txt`

## Notes

- `gateway install` now registers the service at the user level on macOS and Linux, and creates a Windows task definition command for Windows hosts.
- The installer prefers the repo-local `.venv` so the daemon and local run path use the same Python environment.
- The dashboard is centered on gateway operations, not the earlier generic deployment-plan UI.
