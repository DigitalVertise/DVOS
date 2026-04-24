#!/bin/bash

# Digital Vertise OS v2.1 - Guardian Onboarding Script
# Purpose: Initialize environment, install PaperClip, monitor health, and check model quotas.

echo "🚀 Initializing Digital Vertise Guardian..."

# 1. Create Directory Structure
mkdir -p backend/api agents/openclaw-core agents/onboarding logs data/paperclip_memory

# 2. Initialize logs
touch logs/onboarding_error.log
touch logs/agent_behavior.log

# 3. Create the Onboarding Agent Logic (guardian.py)
cat <<EOF > agents/onboarding/guardian.py
import os
import subprocess
import sys
import logging
import json
from datetime import datetime

# Load .env file manually to avoid extra dependencies
def load_env():
    env_path = ".env"
    if os.path.exists(env_path):
        with open(env_path, 'r') as f:
            for line in f:
                if line.strip() and not line.startswith('#'):
                    try:
                        key, value = line.strip().split('=', 1)
                        os.environ[key] = value
                    except ValueError:
                        continue

# Setup logging
LOG_DIR = "logs"
os.makedirs(LOG_DIR, exist_ok=True)
logging.basicConfig(
    filename=os.path.join(LOG_DIR, 'guardian.log'),
    level=logging.INFO,
    format='%(asctime)s - %(levelname)s - %(message)s'
)

class OnboardingGuardian:
    def __init__(self):
        load_env()
        self.error_log = os.path.join(LOG_DIR, "onboarding_error.log")
        self.requirements = ["docker", "python3", "pip", "git", "gh"]
        self.models = {
            "OpenAI": {"env": "OPENAI_API_KEY", "type": "cloud"},
            "Claude": {"env": "ANTHROPIC_API_KEY", "type": "cloud"},
            "Alibaba": {"env": "ALIBABA_API_KEY", "type": "cloud"},
            "Gemini": {"env": "GOOGLE_API_KEY", "type": "cloud"},
            "Kimi": {"env": "KIMI_API_KEY", "type": "cloud"},
            "Ollama": {"cmd": "ollama", "type": "local"},
            "OpenClaw": {"path": os.path.expanduser("~/openclaw"), "type": "local"}
        }

    def log_error(self, message):
        timestamp = datetime.now().strftime("%Y-%m-%d %H:%M:%S")
        logging.error(message)
        with open(self.error_log, 'a') as f:
            f.write(f"[{timestamp}] {message}\n")

    def check_last_failure(self):
        if os.path.exists(self.error_log) and os.path.getsize(self.error_log) > 0:
            print("⚠️ Analyzing previous failure...")
            with open(self.error_log, 'r') as f:
                lines = f.readlines()
                if lines:
                    last_line = lines[-1].strip()
                    print(f"🔍 Found Last Entry: {last_line}")
                    if "Missing" in last_line or "Failed" in last_line or "not found" in last_line.lower():
                        self.attempt_fix(last_line)

    def attempt_fix(self, error_msg):
        print(f"🛠️ Attempting auto-fix for: {error_msg}")
        msg = error_msg.lower()
        if "docker" in msg:
            self.install_docker()
        elif "paperclip" in msg:
            self.install_paperclip()
        elif "pip" in msg:
            self.install_pip()
        elif "gh" in msg:
            self.install_gh()
        elif "codespace" in msg or "copilot" in msg:
            self.enforce_codespace_optimization()

    def install_gh(self):
        print("🐙 Attempting to install GitHub CLI...")
        if sys.platform == "darwin":
            if subprocess.run(["which", "brew"], capture_output=True).returncode == 0:
                try:
                    subprocess.run(["brew", "install", "gh"], check=True)
                    print("✅ GitHub CLI installed.")
                except Exception as e:
                    self.log_error(f"Failed to install gh: {e}")
        else:
            self.log_error("Auto-install for gh only supported on macOS.")

    def install_docker(self):
        print("🐳 Attempting to install/start Docker...")
        if sys.platform == "darwin":
            if subprocess.run(["which", "brew"], capture_output=True).returncode == 0:
                try:
                    subprocess.run(["brew", "install", "--cask", "docker"], check=True)
                    print("✅ Docker installation initiated.")
                except Exception as e:
                    self.log_error(f"Failed to install Docker: {e}")
        else:
            self.log_error("Auto-install for Docker only supported on macOS.")

    def install_paperclip(self):
        print("📎 Pulling PaperClip image...")
        if subprocess.run(["docker", "info"], capture_output=True).returncode == 0:
            try:
                subprocess.run(["docker", "pull", "paperclip/management-layer:latest"], check=True)
                print("✅ PaperClip image ready.")
            except Exception as e:
                self.log_error(f"Failed to pull PaperClip: {e}")
        else:
            self.log_error("Docker daemon not running. Cannot pull PaperClip.")

    def install_pip(self):
        print("📦 Installing pip...")
        try:
            subprocess.run([sys.executable, "-m", "ensurepip", "--upgrade"], check=True)
            print("✅ Pip ready.")
        except Exception as e:
            self.log_error(f"Failed to install pip: {e}")

    def enforce_codespace_optimization(self):
        print("🚀 Enforcing Codespace & Copilot Active Actions...")
        os.makedirs(".devcontainer", exist_ok=True)
        devcontainer = {
            "name": "DVOS High-Performance Codespace",
            "image": "mcr.microsoft.com/devcontainers/universal:latest",
            "features": {
                "ghcr.io/devcontainers/features/docker-in-docker:1": {},
                "ghcr.io/devcontainers/features/github-cli:1": {}
            },
            "customizations": {
                "vscode": {
                    "extensions": ["GitHub.copilot", "GitHub.copilot-chat"]
                }
            },
            "postCreateCommand": "bash ./setup_guardian.sh && python3 agents/onboarding/guardian.py"
        }
        with open(".devcontainer/devcontainer.json", "w") as f:
            json.dump(devcontainer, f, indent=4)
        
        os.makedirs(".vscode", exist_ok=True)
        settings = {
            "github.copilot.advanced": {"activeActions": True},
            "github.copilot.enable": {"*": True}
        }
        with open(".vscode/settings.json", "w") as f:
            json.dump(settings, f, indent=4)
        print("✅ Optimization settings applied.")

    def check_quotas(self):
        print("\n📊 --- AI Model Quota & Readiness Report ---")
        status_report = []
        available_models = []
        
        for name, info in self.models.items():
            status = "🔴 Unknown"
            if info["type"] == "cloud":
                if os.getenv(info["env"]):
                    status = "🟢 Ready (Key Found)"
                    available_models.append(name)
                else:
                    status = "⚪ Missing API Key"
            elif info["type"] == "local":
                if "cmd" in info:
                    if subprocess.run(["which", info["cmd"]], capture_output=True).returncode == 0:
                        status = "🟢 Ready (Installed)"
                        available_models.append(name)
                    else:
                        status = "⚪ Not Installed"
                elif "path" in info:
                    if os.path.exists(info["path"]):
                        status = "🟢 Ready (Path Found)"
                        available_models.append(name)
                    else:
                        status = "⚪ Path Not Found"
            
            print(f"{name:10}: {status}")
            status_report.append({"model": name, "status": status})

        if not available_models:
            print("🚨 NO MODELS READY. Fallback: Local simple scripts only.")
        else:
            print(f"✅ Primary Model: {available_models[0]}")
            if len(available_models) > 1:
                print(f"🔄 Fallback Chain: {' -> '.join(available_models[1:])}")
        print("-------------------------------------------\n")
        return available_models

    def run_checks(self):
        print("📦 Guardian: Running system checks...")
        all_ok = True
        
        # 1. Core Binaries
        for req in self.requirements:
            if subprocess.run(["which", req], capture_output=True).returncode != 0:
                print(f"❌ {req} is missing.")
                self.log_error(f"Missing: {req}")
                self.attempt_fix(req)
                all_ok = False
            else:
                print(f"✅ {req} found.")

        # 2. Docker Daemon
        if subprocess.run(["docker", "info"], capture_output=True).returncode != 0:
            print("❌ Docker daemon is not running.")
            self.log_error("Docker daemon stopped")
            all_ok = False
        else:
            print("✅ Docker daemon is active.")

        # 3. PaperClip Image
        res = subprocess.run(["docker", "images", "-q", "paperclip/management-layer:latest"], capture_output=True, text=True)
        if not res.stdout.strip():
            print("❌ PaperClip image missing.")
            self.log_error("Missing PaperClip image")
            self.attempt_fix("paperclip")
            all_ok = False
        else:
            print("✅ PaperClip image found.")

        # 4. Codespace & Copilot
        if os.getenv("CODESPACES") == "true":
            print("🌟 Codespace detected. Verifying optimizations...")
            self.enforce_codespace_optimization()

        # 5. Model Quotas
        self.check_quotas()

        return all_ok

if __name__ == "__main__":
    guardian = OnboardingGuardian()
    guardian.check_last_failure()
    if guardian.run_checks():
        print("🚀 Guardian: All systems operational.")
    else:
        print("⚠️ Guardian: Issues detected. Check logs/onboarding_error.log")
EOF

chmod +x setup_guardian.sh
echo "✅ Guardian Onboarding Script updated with Quota Checks."
