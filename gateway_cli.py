#!/usr/bin/env python3

import argparse
import json
import subprocess
import sys
import webbrowser
from pathlib import Path
from typing import Optional

from api.main import (
    BootstrapRequest,
    OnboardRequest,
    apply_onboarding,
    build_runtime_status,
    complete_bootstrap,
    install_daemon,
    load_config,
    render_daemon_files,
    save_config,
    seed_workspace,
    uninstall_daemon,
)


REPO_ROOT = Path(__file__).resolve().parent


def prompt(text: str, default: str) -> str:
    value = input(f"{text} [{default}]: ").strip()
    return value or default


def parse_csv(value: str) -> list[str]:
    return [item.strip() for item in value.split(",") if item.strip()]


def run_local_command(command: list[str], cwd: Optional[Path] = None) -> int:
    result = subprocess.run(command, cwd=str(cwd or REPO_ROOT), check=False)
    return result.returncode


def cmd_onboard(_: argparse.Namespace) -> int:
    request = OnboardRequest(
        agent_name=prompt("Agent name", "Gateway Operator"),
        workspace_root=prompt("Workspace root", load_config().workspace.root),
        gateway_port=int(prompt("Gateway port", "18789")),
        model_provider=prompt("Model provider", "openai"),
        model_name=prompt("Model name", "gpt-5.4"),
        tools_profile=prompt("Tools profile", "coding"),
        sandbox_runtime=prompt("Sandbox runtime", "docker"),
        enabled_channels=parse_csv(prompt("Enable channels (comma-separated)", "webchat")),
        enabled_plugins=parse_csv(prompt("Enable plugins (comma-separated)", "skills-core,web-connectors")),
        install_daemon=prompt("Install daemon after onboarding", "yes").lower() in {"y", "yes", "true", "1"},
    )
    config = apply_onboarding(request)
    print(json.dumps(config.model_dump(), indent=2))
    print("\nDaemon previews:")
    for artifact in render_daemon_files(config):
        print(f"- {artifact.platform}: {artifact.path}")
    if request.install_daemon:
        result = install_daemon(config)
        print("\nDaemon install result:")
        print(json.dumps(result, indent=2))
    return 0


def cmd_configure(_: argparse.Namespace) -> int:
    config = load_config()
    print(json.dumps(config.model_dump(), indent=2))
    return 0


def cmd_bootstrap(_: argparse.Namespace) -> int:
    config = load_config()
    seed_workspace(config)
    request = BootstrapRequest(
        operator_name=prompt("Operator name", config.workspace.agent_name),
        role=prompt("Role", "Owner"),
        goals=prompt("Primary goals", "Reliable gateway ops, model routing, and channel delivery."),
        communication_style=prompt("Communication style", "Direct, concise, implementation-first."),
    )
    complete_bootstrap(config, request)
    print("Bootstrap completed.")
    return 0


def cmd_gateway_status(_: argparse.Namespace) -> int:
    print(json.dumps(build_runtime_status(load_config()).model_dump(), indent=2))
    return 0


def cmd_gateway_install(_: argparse.Namespace) -> int:
    config = load_config()
    save_config(config)
    result = install_daemon(config)
    print(json.dumps(result, indent=2))
    return 0 if result.get("installed") else 1


def cmd_gateway_uninstall(_: argparse.Namespace) -> int:
    result = uninstall_daemon()
    print(json.dumps(result, indent=2))
    return 0 if result.get("removed") else 1


def cmd_gateway_preview(_: argparse.Namespace) -> int:
    config = load_config()
    artifacts = render_daemon_files(config)
    print("Generated daemon files:")
    for artifact in artifacts:
        print(f"- {artifact.platform}: {artifact.path}")
    return 0


def cmd_dashboard(_: argparse.Namespace) -> int:
    status = build_runtime_status(load_config())
    webbrowser.open(status.control_ui_url)
    print(f"Opened {status.control_ui_url}")
    return 0


def cmd_docker_up(_: argparse.Namespace) -> int:
    return run_local_command(["docker", "compose", "up", "--build"], REPO_ROOT)


def cmd_docker_down(_: argparse.Namespace) -> int:
    return run_local_command(["docker", "compose", "down"], REPO_ROOT)


def cmd_docker_logs(args: argparse.Namespace) -> int:
    command = ["docker", "compose", "logs", "-f"]
    if args.service:
        command.append(args.service)
    return run_local_command(command, REPO_ROOT)


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description="Gateway Factory CLI")
    subparsers = parser.add_subparsers(dest="command", required=True)

    subparsers.add_parser("onboard")
    subparsers.add_parser("configure")
    subparsers.add_parser("bootstrap")
    subparsers.add_parser("dashboard")

    gateway = subparsers.add_parser("gateway")
    gateway_sub = gateway.add_subparsers(dest="gateway_command", required=True)
    gateway_sub.add_parser("status")
    gateway_sub.add_parser("preview")
    gateway_sub.add_parser("install")
    gateway_sub.add_parser("uninstall")

    docker = subparsers.add_parser("docker")
    docker_sub = docker.add_subparsers(dest="docker_command", required=True)
    docker_sub.add_parser("up")
    docker_sub.add_parser("down")
    logs = docker_sub.add_parser("logs")
    logs.add_argument("service", nargs="?")

    return parser


def main() -> int:
    parser = build_parser()
    args = parser.parse_args()

    if args.command == "onboard":
        return cmd_onboard(args)
    if args.command == "configure":
        return cmd_configure(args)
    if args.command == "bootstrap":
        return cmd_bootstrap(args)
    if args.command == "dashboard":
        return cmd_dashboard(args)
    if args.command == "gateway" and args.gateway_command == "status":
        return cmd_gateway_status(args)
    if args.command == "gateway" and args.gateway_command == "preview":
        return cmd_gateway_preview(args)
    if args.command == "gateway" and args.gateway_command == "install":
        return cmd_gateway_install(args)
    if args.command == "gateway" and args.gateway_command == "uninstall":
        return cmd_gateway_uninstall(args)
    if args.command == "docker" and args.docker_command == "up":
        return cmd_docker_up(args)
    if args.command == "docker" and args.docker_command == "down":
        return cmd_docker_down(args)
    if args.command == "docker" and args.docker_command == "logs":
        return cmd_docker_logs(args)

    parser.print_help()
    return 1


if __name__ == "__main__":
    sys.exit(main())
