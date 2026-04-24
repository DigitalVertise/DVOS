#!/usr/bin/env bash

# ─────────────────────────────────────────────────────────────
# GitHub Universal Installer
# (Vercel | Docker | Render | Daytona | CI/CD | VM | USB)
# ─────────────────────────────────────────────────────────────

# ── Configuration ────────────────────────────────────────────
# Set your default GitHub owner/org here so you are not prompted every time.
# Override at runtime by entering a full URL when asked.
DEFAULT_GITHUB_OWNER="digitalvertise"

TITLE="GitHub Universal Installer"
AUDIT_LOG=()

# ── Helpers ──────────────────────────────────────────────────

function fail() {
  echo "❌ $1"
  exit 1
}

function warn() {
  echo "⚠️  $1"
}

function banner() {
  echo
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  echo " $1"
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  echo
}

function confirm_continue() {
  read -p "$1 (Y/n)? " confirm
  if [[ "$confirm" =~ ^[Nn]$ ]]; then
    fail "Cancelled."
  fi
}

function audit_add() {
  AUDIT_LOG+=("$1")
}

# ── Dependency Check / Self-Audit ────────────────────────────

function check_command() {
  local cmd="$1"
  local label="${2:-$1}"
  if command -v "$cmd" &>/dev/null; then
    local ver
    ver=$("$cmd" --version 2>&1 | head -1)
    if [[ -z "$ver" ]] || echo "$ver" | grep -qi "no such file\|not found\|error"; then
      audit_add "[BROKE]  $label  (found but broken)"
      return 1
    fi
    if [[ ${#ver} -gt 30 ]]; then
      ver="${ver:0:30}..."
    fi
    audit_add "[OK]     $label  ($ver)"
    return 0
  else
    audit_add "[MISS]   $label  (not installed)"
    return 1
  fi
}

function print_audit_table() {
  echo
  echo "┌──────────────────────────────────────────────────┐"
  echo "│  Dependency Audit Report                         │"
  echo "├──────────────────────────────────────────────────┤"
  for entry in "${AUDIT_LOG[@]}"; do
    printf "│  %-48s│\n" "$entry"
  done
  echo "├──────────────────────────────────────────────────┤"

  local missing=0
  for entry in "${AUDIT_LOG[@]}"; do
    if [[ "$entry" == *"[MISS]"* ]] || [[ "$entry" == *"[BROKE]"* ]]; then
      ((missing++)) || true
    fi
  done

  if [[ "$missing" -eq 0 ]]; then
    echo "│  All dependencies found.                         │"
  else
    printf "│  %-48s│\n" "$missing dependency(ies) missing or broken"
  fi
  echo "└──────────────────────────────────────────────────┘"
  echo
}

# ── Auto-Install Helpers ─────────────────────────────────────

function detect_pkg_manager() {
  if command -v brew &>/dev/null; then
    echo "brew"
  elif command -v apt-get &>/dev/null; then
    echo "apt"
  elif command -v yum &>/dev/null; then
    echo "yum"
  else
    echo "none"
  fi
}

function try_install() {
  local cmd="$1"
  local label="$2"
  local install_cmd="$3"

  if command -v "$cmd" &>/dev/null; then
    return 0
  fi

  echo "  Installing $label ..."
  if eval "$install_cmd" 2>&1; then
    echo "  [INSTALLED] $label"
    return 0
  else
    echo "  [FAILED]    $label -- install manually"
    return 1
  fi
}

function install_missing_deps() {
  local pkg_mgr
  pkg_mgr=$(detect_pkg_manager)

  echo
  echo "Checking and installing missing dependencies..."
  echo

  # ── Homebrew (macOS) ──────────────────────────────────────
  if [[ "$(uname)" == "Darwin" ]] && ! command -v brew &>/dev/null; then
    echo "  Homebrew not found. Installing Homebrew (required for macOS installs)..."
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" || warn "Homebrew install failed"
    pkg_mgr="brew"
  fi

  # ── Core: git ─────────────────────────────────────────────
  if ! command -v git &>/dev/null; then
    case "$pkg_mgr" in
      brew) try_install "git" "git" "brew install git" ;;
      apt)  try_install "git" "git" "sudo apt-get install -y git" ;;
      yum)  try_install "git" "git" "sudo yum install -y git" ;;
      *)    warn "Cannot auto-install git. Install manually." ;;
    esac
  fi

  # ── Core: curl ────────────────────────────────────────────
  if ! command -v curl &>/dev/null; then
    case "$pkg_mgr" in
      brew) try_install "curl" "curl" "brew install curl" ;;
      apt)  try_install "curl" "curl" "sudo apt-get install -y curl" ;;
      yum)  try_install "curl" "curl" "sudo yum install -y curl" ;;
      *)    warn "Cannot auto-install curl. Install manually." ;;
    esac
  fi

  # ── Node.js + npm ─────────────────────────────────────────
  if ! command -v node &>/dev/null; then
    case "$pkg_mgr" in
      brew) try_install "node" "Node.js" "brew install node" ;;
      apt)  try_install "node" "Node.js" "curl -fsSL https://deb.nodesource.com/setup_lts.x | sudo -E bash - && sudo apt-get install -y nodejs" ;;
      *)    warn "Cannot auto-install Node.js. Install from https://nodejs.org" ;;
    esac
  fi

  # ── Python3 + pip3 ────────────────────────────────────────
  if ! command -v python3 &>/dev/null; then
    case "$pkg_mgr" in
      brew) try_install "python3" "Python 3" "brew install python3" ;;
      apt)  try_install "python3" "Python 3" "sudo apt-get install -y python3 python3-pip" ;;
      *)    warn "Cannot auto-install Python 3. Install from https://python.org" ;;
    esac
  fi

  # ── Docker ────────────────────────────────────────────────
  if ! command -v docker &>/dev/null; then
    case "$pkg_mgr" in
      brew) try_install "docker" "Docker" "brew install --cask docker" ;;
      *)    warn "Docker not installed. Get it from https://docs.docker.com/get-docker/" ;;
    esac
  fi

  # ── Vercel CLI ────────────────────────────────────────────
  if ! command -v vercel &>/dev/null; then
    if command -v npm &>/dev/null; then
      try_install "vercel" "Vercel CLI" "npm install -g vercel" || true
    else
      warn "Cannot install Vercel CLI (npm not available)"
    fi
  fi

  # ── GitHub CLI (gh) ───────────────────────────────────────
  if ! command -v gh &>/dev/null; then
    case "$pkg_mgr" in
      brew) try_install "gh" "GitHub CLI (gh)" "brew install gh" ;;
      apt)  try_install "gh" "GitHub CLI (gh)" "curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg | sudo dd of=/usr/share/keyrings/githubcli-archive-keyring.gpg && echo 'deb [arch=\$(dpkg --print-architecture) signed-by=/usr/share/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main' | sudo tee /etc/apt/sources.list.d/github-cli.list > /dev/null && sudo apt-get update && sudo apt-get install -y gh" ;;
      *)    warn "Cannot auto-install GitHub CLI. Get it from https://cli.github.com" ;;
    esac
  fi

  echo
  echo "Dependency installation complete."
}

# ── Startup Check ────────────────────────────────────────────
# Runs automatically when the script starts.
# Checks all dependencies, shows audit table, offers to install missing ones.

function startup_check() {
  banner "Startup: Checking Dependencies"
  AUDIT_LOG=()

  # Core (required)
  check_command "bash"    "bash"
  check_command "git"     "git"
  check_command "curl"    "curl"

  # Runtime
  check_command "node"          "node"            || true
  check_command "npm"           "npm"             || true
  check_command "python3"       "python3"         || true
  check_command "pip3"          "pip3"            || true

  # Deployment tools
  check_command "docker"        "docker"          || true
  check_command "vercel"        "vercel CLI"      || true
  check_command "gh"            "GitHub CLI (gh)" || true

  # VM / USB (optional, advanced)
  check_command "VBoxManage"    "VirtualBox"      || true
  check_command "virt-install"  "KVM virt-install" || true

  print_audit_table

  # Count missing + broken
  local missing=0
  for entry in "${AUDIT_LOG[@]}"; do
    if [[ "$entry" == *"[MISS]"* ]] || [[ "$entry" == *"[BROKE]"* ]]; then
      ((missing++)) || true
    fi
  done

  if [[ "$missing" -gt 0 ]]; then
    read -p "Install missing dependencies automatically? (Y/n) " do_install
    if [[ ! "$do_install" =~ ^[Nn]$ ]]; then
      install_missing_deps
      # Re-run audit after install
      echo
      AUDIT_LOG=()
      check_command "bash"    "bash"
      check_command "git"     "git"
      check_command "curl"    "curl"
      check_command "node"          "node"            || true
      check_command "npm"           "npm"             || true
      check_command "python3"       "python3"         || true
      check_command "pip3"          "pip3"            || true
      check_command "docker"        "docker"          || true
      check_command "vercel"        "vercel CLI"      || true
      check_command "gh"            "GitHub CLI (gh)" || true
      check_command "VBoxManage"    "VirtualBox"      || true
      check_command "virt-install"  "KVM virt-install" || true
      print_audit_table
    fi
  else
    echo "All dependencies are ready."
  fi
}

function run_audit() {
  banner "Self-Audit: Dependencies & Environment"
  AUDIT_LOG=()

  check_command "bash"    "bash"
  check_command "git"     "git"
  check_command "curl"    "curl"
  check_command "node"          "node"            || true
  check_command "npm"           "npm"             || true
  check_command "python3"       "python3"         || true
  check_command "pip3"          "pip3"            || true
  check_command "docker"        "docker"          || true
  check_command "vercel"        "vercel CLI"      || true
  check_command "gh"            "GitHub CLI (gh)" || true
  check_command "VBoxManage"    "VirtualBox"      || true
  check_command "virt-install"  "KVM virt-install" || true

  print_audit_table

  local missing=0
  for entry in "${AUDIT_LOG[@]}"; do
    if [[ "$entry" == *"[MISS]"* ]] || [[ "$entry" == *"[BROKE]"* ]]; then
      ((missing++)) || true
    fi
  done

  if [[ "$missing" -gt 0 ]]; then
    read -p "Install missing dependencies now? (Y/n) " do_install
    if [[ ! "$do_install" =~ ^[Nn]$ ]]; then
      install_missing_deps
      echo
      AUDIT_LOG=()
      check_command "bash"    "bash"
      check_command "git"     "git"
      check_command "curl"    "curl"
      check_command "node"          "node"            || true
      check_command "npm"           "npm"             || true
      check_command "python3"       "python3"         || true
      check_command "pip3"          "pip3"            || true
      check_command "docker"        "docker"          || true
      check_command "vercel"        "vercel CLI"      || true
      check_command "gh"            "GitHub CLI (gh)" || true
      check_command "VBoxManage"    "VirtualBox"      || true
      check_command "virt-install"  "KVM virt-install" || true
      print_audit_table
    fi
  fi
}

# ── GitHub URL Handling ──────────────────────────────────────

function validate_github_url() {
  local url="$1"
  # Must match https://github.com/owner/repo or git@github.com:owner/repo
  if [[ "$url" =~ ^https://github\.com/[^/]+/[^/]+$ ]] || \
     [[ "$url" =~ ^git@github\.com:[^/]+/[^/]+$ ]]; then
    return 0
  fi
  return 1
}

function ask_github_repo() {
  banner "GitHub Repository"

  if [[ -n "$DEFAULT_GITHUB_OWNER" ]]; then
    echo "Default GitHub owner: $DEFAULT_GITHUB_OWNER"
    echo "Enter a repo name OR a full GitHub URL."
    echo
    echo "  Examples:  my-app                                    -> https://github.com/$DEFAULT_GITHUB_OWNER/my-app"
    echo "             https://github.com/other-org/other-repo   -> used as-is"
    echo
    read -p "Repo name or full URL: " INPUT
  else
    read -p "GitHub URL (e.g., https://github.com/you/app): " INPUT
  fi

  INPUT="${INPUT%/}"
  INPUT="${INPUT%.git}"

  if [[ -z "$INPUT" ]]; then
    fail "GitHub repo is required."
  fi

  # If user entered just a repo name (no slashes), build the full URL
  if [[ "$INPUT" != *"/"* ]]; then
    GITHUB_URL="https://github.com/${DEFAULT_GITHUB_OWNER}/${INPUT}"
  elif [[ "$INPUT" != http* ]] && [[ "$INPUT" != git@* ]]; then
    # owner/repo without protocol
    GITHUB_URL="https://github.com/${INPUT}"
  else
    GITHUB_URL="$INPUT"
  fi

  if ! validate_github_url "$GITHUB_URL"; then
    echo
    echo "❌ Invalid GitHub URL: $GITHUB_URL"
    echo "   Expected format: https://github.com/owner/repo-name"
    echo "   Or just enter the repo name (owner defaults to '$DEFAULT_GITHUB_OWNER')"
    fail "Please re-run and provide a valid repo."
  fi

  GITHUB_REPO_NAME=$(basename "$GITHUB_URL" ".git")

  echo
  echo "📦 Repository: $GITHUB_URL"
  echo "📂 Repo name:  $GITHUB_REPO_NAME"
}

# ── Clone helper with error handling ─────────────────────────

function safe_clone() {
  local url="$1"
  local dest="$2"

  echo "📂 Cloning $url to $dest ..."
  if ! git clone "$url" "$dest" 2>&1; then
    echo
    echo "❌ git clone failed. Possible causes:"
    echo "   - Repository does not exist or is private"
    echo "   - No internet connection"
    echo "   - URL is a profile, not a repo (needs owner/repo)"
    fail "Clone failed for: $url"
  fi
}

# ── Main Menu ────────────────────────────────────────────────

function main_menu() {
  echo
  echo "🚀 $TITLE"
  echo
  echo "Choose target:"
  echo "   1) Install on local device            [Target: Local Filesystem]"
  echo "   2) Install / Deploy on Vercel         [Target: Vercel Cloud]"
  echo "   3) Install / Run with Docker          [Target: Local Docker Container]"
  echo "   4) Install / Deploy on Render         [Target: Render Cloud]"
  echo "   5) Deploy to Daytona sandbox          [Target: Daytona Cloud]"
  echo "   6) Auto-generate app folders (SaaS factory)"
  echo "   7) Install via GitHub Actions CI/CD (auto-deploy)"
  echo "   8) Create bootable USB (Kali + Docker + Ollama) [advanced]"
  echo "   9) Create Docker container with Ubuntu"
  echo "  10) Create VM (KVM / VirtualBox)"
  echo "  11) Run self-audit (check dependencies)"
  echo "  12) Instant Project from Template"
  echo "  13) Repair All (fix missing/broken dependencies)"
  echo "  14) Push Folder to GitHub Repo         [Target: GitHub Cloud]"
  echo "  15) Maximize Codespace & Copilot       [Target: GitHub Codespaces]"
  echo "  16) AI Model Quota & Fallback Dashboard [Status: Real-time]"
  echo
  read -p "$TITLE> Option (1-16): " opt

  case "$opt" in
    1)  install_local ;;
    2)  install_vercel ;;
    3)  install_docker ;;
    4)  install_render ;;
    5)  install_daytona ;;
    6)  generate_app_folders ;;
    7)  install_ci_cd ;;
    8)  create_bootable_usb ;;
    9)  create_ubuntu_docker ;;
    10) create_vm ;;
    11) run_audit ;;
    12) template_gallery ;;
    13) repair_all ;;
    14) push_folder_to_repo ;;
    15) maximize_codespace ;;
    16) run_quota_dashboard ;;
    *)  fail "Invalid option: $opt" ;;
  esac
}

# ── 16) AI Model Quota Dashboard ───────────────────────────

function run_quota_dashboard() {
  banner "AI Model Quota & Fallback Dashboard"
  if [ -f "agents/onboarding/guardian.py" ]; then
    python3 agents/onboarding/guardian.py
  else
    echo "❌ Guardian Agent not found. Run Option 13 or ./setup_guardian.sh first."
  fi
}

# ── 14) Push Folder to GitHub Repo ──────────────────────────

function push_folder_to_repo() {
  banner "Push Folder to GitHub Repo"
  
  read -p "Local folder path: " FOLDER_PATH
  if [ ! -d "$FOLDER_PATH" ]; then
    echo "📂 Folder does not exist. Creating $FOLDER_PATH..."
    mkdir -p "$FOLDER_PATH"
  fi

  read -p "GitHub Repo Name (e.g., my-awesome-project): " REPO_NAME
  
  if ! command -v gh &>/dev/null; then
    fail "GitHub CLI (gh) is required for this operation."
  fi

  # Check if repo exists
  if ! gh repo view "$DEFAULT_GITHUB_OWNER/$REPO_NAME" &>/dev/null; then
    echo "🌐 Repo does not exist. Creating $DEFAULT_GITHUB_OWNER/$REPO_NAME..."
    gh repo create "$REPO_NAME" --public --confirm
  fi

  cd "$FOLDER_PATH"
  if [ ! -d ".git" ]; then
    git init
    git remote add origin "https://github.com/$DEFAULT_GITHUB_OWNER/$REPO_NAME.git"
  fi

  git add .
  git commit -m "Initial push from Universal Installer" || echo "Nothing to commit"
  git branch -M main
  git push -u origin main

  echo "✅ Folder content pushed to https://github.com/$DEFAULT_GITHUB_OWNER/$REPO_NAME"
}

# ── 15) Maximize Codespace & Copilot ────────────────────────

function maximize_codespace() {
  banner "Maximize Codespace & Copilot"

  echo "🚀 Setting up optimized .devcontainer for maximum power..."
  mkdir -p .devcontainer
  cat > .devcontainer/devcontainer.json << 'EOF'
{
	"name": "DVOS High-Performance Codespace",
	"image": "mcr.microsoft.com/devcontainers/universal:latest",
	"features": {
		"ghcr.io/devcontainers/features/docker-in-docker:1": {},
		"ghcr.io/devcontainers/features/github-cli:1": {}
	},
	"customizations": {
		"vscode": {
			"extensions": [
				"GitHub.copilot",
				"GitHub.copilot-chat",
				"ms-azuretools.vscode-docker",
				"ms-python.python"
			]
		}
	},
	"postCreateCommand": "bash ./setup_guardian.sh && python3 agents/onboarding/guardian.py",
	"remoteUser": "codespace"
}
EOF

  echo "✅ Codespace configuration generated."
  echo "🚀 Enabling Copilot Active Actions via workspace settings..."
  mkdir -p .vscode
  cat > .vscode/settings.json << 'EOF'
{
    "github.copilot.advanced": {
        "activeActions": true
    },
    "github.copilot.enable": {
        "*": true
    }
}
EOF
  echo "✅ Copilot Active Actions enabled in workspace settings."
}

# ── Dashboard Helper ────────────────────────────────────────

function launch_dashboard() {
  banner "Launching Dashboard"
  echo "🚀 Opening Digital Vertise OS Dashboard..."
  
  if [[ "$(uname)" == "Darwin" ]]; then
    open "http://localhost:3000"
  elif command -v xdg-open &>/dev/null; then
    xdg-open "http://localhost:3000"
  else
    echo "👉 Dashboard ready at: http://localhost:3000"
  fi
}

# ── 1) Install on local device ──────────────────────────────

function install_local() {
  ask_github_repo

  banner "Install on local device"

  read -p "Local directory (default: ./$GITHUB_REPO_NAME): " LOCAL_DIR
  LOCAL_DIR="${LOCAL_DIR:-./$GITHUB_REPO_NAME}"

  if [ -d "$LOCAL_DIR" ]; then
    warn "$LOCAL_DIR already exists."
    read -p "Update existing directory instead of re-cloning? (Y/n): " update_existing
    if [[ "$update_existing" =~ ^[Nn]$ ]]; then
       rm -rf "$LOCAL_DIR"
       safe_clone "$GITHUB_URL" "$LOCAL_DIR"
    else
       cd "$LOCAL_DIR" && git pull || warn "Git pull failed."
    fi
  else
    safe_clone "$GITHUB_URL" "$LOCAL_DIR"
  fi

  cd "$LOCAL_DIR"
  
  echo "📦 Installing dependencies..."
  if [ -f "package.json" ]; then
    npm install
  fi
  if [ -f "requirements.txt" ]; then
    python3 -m pip install -r requirements.txt
  fi

  echo "✅ Local install complete."
  
  read -p "Launch the application now? (Y/n): " do_launch
  if [[ ! "$do_launch" =~ ^[Nn]$ ]]; then
    if [ -f "start-web.sh" ]; then
       chmod +x start-web.sh
       ./start-web.sh &
       sleep 5
       launch_dashboard
    elif [ -f "package.json" ]; then
       npm run dev &
       sleep 5
       launch_dashboard
    fi
  fi
}

# ── 2) Install / Deploy to Vercel ───────────────────────────

function install_vercel() {
  ask_github_repo

  banner "Deploy to Vercel (frontend)"

  echo "🚀 Step 1 - Push repo to GitHub (if not already done)"
  echo "  cd $GITHUB_REPO_NAME"
  echo "  git remote set-url origin git@github.com:${DEFAULT_GITHUB_OWNER}/${GITHUB_REPO_NAME}.git"
  echo "  git push origin main"

  echo
  echo "🚀 Step 2 - Vercel setup"
  echo "  - Go to Vercel -> New Project -> Import git repo: $GITHUB_REPO_NAME"
  echo "  - Add Vercel secrets (VERCEL_TOKEN, VERCEL_ORG_ID, VERCEL_PROJECT_ID)"
  echo "  - Deploy and get URL like https://$GITHUB_REPO_NAME.vercel.app"

  read -p "Have you pushed $GITHUB_REPO_NAME to GitHub (Y/n)? " confirm
  [[ "$confirm" =~ ^[Nn]$ ]] && fail "Push repo first."

  echo "✅ Vercel deployment ready. Check Vercel dashboard."
}

# ── 3) Install / Run with Docker ────────────────────────────

function install_docker() {
  ask_github_repo

  banner "Install with Docker (container)"

  read -p "Local directory (default: ./$GITHUB_REPO_NAME): " LOCAL_DIR
  LOCAL_DIR="${LOCAL_DIR:-./$GITHUB_REPO_NAME}"

  if [ ! -d "$LOCAL_DIR" ]; then
    safe_clone "$GITHUB_URL" "$LOCAL_DIR"
  else
    echo "📂 Using existing $LOCAL_DIR"
  fi

  cd "$LOCAL_DIR"

  if [ ! -f "Dockerfile" ] && [ ! -f "docker-compose.yml" ]; then
    echo "💡 No Docker configuration found. Creating default Dockerfile..."
    cat > Dockerfile << 'DOCKERFILE'
FROM node:18-alpine
WORKDIR /app
COPY package*.json ./
RUN npm install --production
COPY . .
EXPOSE 3000
CMD ["npm", "start"]
DOCKERFILE
  fi

  echo "🚀 Building Docker image..."
  docker build -t "$GITHUB_REPO_NAME" .

  echo "🚀 Running container..."
  docker stop "$GITHUB_REPO_NAME" 2>/dev/null || true
  docker rm "$GITHUB_REPO_NAME" 2>/dev/null || true
  
  # Check if it's the DVOS project (uses 3000 and 8000)
  if [ -f "docker-compose.yml" ]; then
    docker-compose up -d
  else
    docker run -d -p 3000:3000 --name "$GITHUB_REPO_NAME" "$GITHUB_REPO_NAME"
  fi

  echo "✅ Docker app is initializing..."
  sleep 5
  launch_dashboard
}

# ── 4) Install / Deploy on Render ───────────────────────────

function install_render() {
  ask_github_repo

  banner "Deploy to Render (backend)"

  read -p "Local directory (default: ./$GITHUB_REPO_NAME): " DIR
  DIR="${DIR:-./$GITHUB_REPO_NAME}"

  if [ ! -d "$DIR" ]; then
    safe_clone "$GITHUB_URL" "$DIR"
  else
    echo "📂 Using existing $DIR"
  fi

  cd "$DIR"

  cat > render.yaml << 'RENDERYAML'
services:
  - type: web
    name: vision-labs-saas
    runtime: python
    src: .
    buildCommand: "pip install -r requirements.txt"
    startCommand: "uvicorn platform.fastapi.main:app --host 0.0.0.0 --port $PORT"
RENDERYAML

  echo "🚀 Push to GitHub:"
  git add render.yaml
  git commit -m "Add Render deployment" || warn "Nothing to commit (render.yaml unchanged)"
  git push origin main || warn "Push failed -- check remote and auth."

  echo
  echo "🚀 In Render:"
  echo "  - Go to https://dashboard.render.com"
  echo "  - New Web Service -> connect GitHub repo"
  echo "  - Select branch; Render auto-deploy"
  echo "  - Get URL like https://vision-labs-saas.onrender.com"

  echo "✅ Render backend setup complete."
}

# ── 5) Deploy to Daytona sandbox ────────────────────────────

function install_daytona() {
  ask_github_repo

  banner "Deploy to Daytona sandbox"

  echo "🚀 Daytona / sandbox setup (GitHub + Daytona)"

  echo "Current Daytona setups usually require:"
  echo "  - GitHub repo connected to Daytona."
  echo "  - Daytona workspace config pointing to your repo."

  echo
  echo "Follow Daytona's docs to create a workspace from:"
  echo "  - Repo: $GITHUB_URL"

  echo "Daytona is still evolving; this is a high-level helper."
  echo "Check Daytona's docs for latest CLI / GUI workflow."

  echo "✅ Daytona deployment stub set up."
}

# ── 6) Auto-generate app folders (SaaS factory) ─────────────

function generate_app_folders() {
  banner "Auto-generate app folders (SaaS factory)"

  read -p "App name (default: vision-labs-saas): " APP_NAME
  APP_NAME="${APP_NAME:-vision-labs-saas}"

  read -p "Directory (default: ./$APP_NAME): " DIR
  DIR="${DIR:-./$APP_NAME}"

  mkdir -p "$DIR"/platform/fastapi/api \
            "$DIR/platform/fastapi/core" \
            "$DIR/platform/fastapi/models" \
            "$DIR/ai-agents/agents" \
            "$DIR/ai-agents/llm_clients" \
            "$DIR/media/books" \
            "$DIR/media/research_papers" \
            "$DIR/media/images" \
            "$DIR/media/videos" \
            "$DIR/platform/frontend/static"

  # FastAPI main
  cat > "$DIR/platform/fastapi/main.py" << 'PYEOF'
from fastapi import FastAPI
from fastapi.staticfiles import StaticFiles

app = FastAPI()

app.mount("/static", StaticFiles(directory="platform/frontend/static"), name="static")

@app.get("/")
def root():
    return {"message": "Vision-Labs SaaS is running. Open /static/index.html"}
PYEOF

  # Simple frontend
  cat > "$DIR/platform/frontend/static/index.html" << HTMLEOF
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8" />
  <title>${APP_NAME} - Demo</title>
</head>
<body>
  <h1>${APP_NAME} - Demo</h1>
  <p>Base URL: <a href="/static/index.html">Open</a></p>
</body>
</html>
HTMLEOF

  # GitHub Actions auto-deploy (Vercel + Render)
  mkdir -p "$DIR/.github/workflows"
  cat > "$DIR/.github/workflows/auto-deploy.yml" << 'YAMLEOF'
name: Auto-deploy Vercel + Render

on:
  push:
    branches:
      - main

env:
  VERCEL_ORG_ID: ${{ secrets.VERCEL_ORG_ID }}
  VERCEL_PROJECT_ID: ${{ secrets.VERCEL_PROJECT_ID }}

jobs:
  deploy-frontend:
    name: Deploy Frontend to Vercel
    runs-on: ubuntu-latest
    steps:
      - name: Checkout
        uses: actions/checkout@v4

      - name: Install Vercel CLI
        run: npm install --global vercel@latest

      - name: Pull Vercel environment
        run: |
          vercel pull --yes --environment=production \
                     --token=${{ secrets.VERCEL_TOKEN }}

      - name: Build project
        run: vercel build --prod --token=${{ secrets.VERCEL_TOKEN }}

      - name: Deploy to Vercel
        run: vercel deploy --prebuilt --prod --token=${{ secrets.VERCEL_TOKEN }}

  deploy-backend:
    name: Deploy Backend to Render
    runs-on: ubuntu-latest
    steps:
      - name: Checkout
        uses: actions/checkout@v4

      - name: Deploy to Render
        uses: JorgeLNJunior/render-deploy@v1.4.5
        with:
          service_id: ${{ secrets.RENDER_SERVICE_ID }}
          api_key: ${{ secrets.RENDER_API_KEY }}
          clear_cache: true
          wait_deploy: true
          github_deployment: true
          deployment_environment: "production"
          github_token: ${{ secrets.GITHUB_TOKEN }}
YAMLEOF

  echo "✅ App folders created: $DIR"
  echo "Run: cd $DIR; git init; git add .; git commit -m 'Initial commit'"
}

# ── 7) Install via GitHub Actions CI/CD ──────────────────────

function install_ci_cd() {
  ask_github_repo

  banner "Install via GitHub Actions CI/CD (auto-deploy workflow)"

  echo "🚀 This adds a GitHub Actions workflow to auto-deploy on push to main."

  read -p "Local directory (default: ./$GITHUB_REPO_NAME): " DIR
  DIR="${DIR:-./$GITHUB_REPO_NAME}"

  if [ ! -d "$DIR" ]; then
    warn "Directory not found: $DIR"
    read -p "Create and clone (Y/n)? " confirm
    [[ "$confirm" =~ ^[Nn]$ ]] && fail "Directory required"
    safe_clone "$GITHUB_URL" "$DIR"
  fi

  mkdir -p "$DIR/.github/workflows"
  cat > "$DIR/.github/workflows/auto-deploy.yml" << 'YAMLEOF'
name: Auto-deploy Vercel + Render

on:
  push:
    branches:
      - main

env:
  VERCEL_ORG_ID: ${{ secrets.VERCEL_ORG_ID }}
  VERCEL_PROJECT_ID: ${{ secrets.VERCEL_PROJECT_ID }}

jobs:
  deploy-frontend:
    name: Deploy Frontend to Vercel
    runs-on: ubuntu-latest
    steps:
      - name: Checkout
        uses: actions/checkout@v4

      - name: Install Vercel CLI
        run: npm install --global vercel@latest

      - name: Pull Vercel environment
        run: |
          vercel pull --yes --environment=production \
                     --token=${{ secrets.VERCEL_TOKEN }}

      - name: Build project
        run: vercel build --prod --token=${{ secrets.VERCEL_TOKEN }}

      - name: Deploy to Vercel
        run: vercel deploy --prebuilt --prod --token=${{ secrets.VERCEL_TOKEN }}

  deploy-backend:
    name: Deploy Backend to Render
    runs-on: ubuntu-latest
    steps:
      - name: Checkout
        uses: actions/checkout@v4

      - name: Deploy to Render
        uses: JorgeLNJunior/render-deploy@v1.4.5
        with:
          service_id: ${{ secrets.RENDER_SERVICE_ID }}
          api_key: ${{ secrets.RENDER_API_KEY }}
          clear_cache: true
          wait_deploy: true
          github_deployment: true
          deployment_environment: "production"
          github_token: ${{ secrets.GITHUB_TOKEN }}
YAMLEOF

  cd "$DIR"
  git add .github/workflows/auto-deploy.yml
  git commit -m "Add GitHub Actions auto-deploy workflow" || warn "Nothing to commit"
  git push origin main || warn "Push failed -- check remote and auth."

  echo "✅ GitHub Actions CI/CD workflow installed."
}

# ── 8) Create bootable USB (Kali + Docker + Ollama) ─────────

function create_bootable_usb() {
  banner "Create bootable USB (Kali + Docker + Ollama) [Linux/macOS]"

  echo "WARNING: This can overwrite your USB drive. Use with care."
  confirm_continue "Continue"

  echo
  echo "Requirements:"
  echo "  - Linux or macOS host"
  echo "  - Kali ISO (download from kali.org)"
  echo "  - USB drive (e.g., /dev/sdb on Linux, /dev/disk2 on macOS)"

  read -p "ISO path (e.g., ~/Downloads/kali-linux.iso): " ISO_PATH
  ISO_PATH="${ISO_PATH/#\~/$HOME}"
  [[ -z "$ISO_PATH" || ! -f "$ISO_PATH" ]] && fail "ISO file not found: $ISO_PATH"

  echo
  echo "Available disks:"
  if command -v diskutil &>/dev/null; then
    diskutil list
  elif command -v lsblk &>/dev/null; then
    lsblk
  else
    echo "(Could not list disks -- enter device path manually)"
  fi

  read -p "Target USB device (e.g., /dev/sdb or /dev/disk2): " USB_DEVICE
  [[ -z "$USB_DEVICE" ]] && fail "USB device required."

  echo "This will destroy everything on $USB_DEVICE!"
  confirm_continue "Confirm overwriting"

  if [[ "$(uname)" == "Darwin" ]]; then
    echo "🚀 macOS: unmounting and writing..."
    diskutil unmountDisk "$USB_DEVICE" || warn "Unmount failed"
    sudo dd if="$ISO_PATH" of="$USB_DEVICE" bs=4m status=progress && sync
  else
    echo "🚀 Linux: writing ISO..."
    sudo dd if="$ISO_PATH" of="$USB_DEVICE" bs=4M status=progress && sync
  fi

  echo
  echo "✅ Bootable USB created."
  echo "After booting Kali, you can install Docker and Ollama."
}

# ── 9) Create Docker container with Ubuntu ───────────────────

function create_ubuntu_docker() {
  banner "Create Docker container with Ubuntu"

  if ! command -v docker &>/dev/null; then
    fail "Docker is not installed. Install Docker first."
  fi

  read -p "Container name (default: ubuntu-dev): " CONTAINER_NAME
  CONTAINER_NAME="${CONTAINER_NAME:-ubuntu-dev}"

  echo "🚀 Pulling Ubuntu image..."
  if ! docker pull ubuntu:latest; then
    fail "Failed to pull Ubuntu image."
  fi

  echo "🚀 Creating container: $CONTAINER_NAME"
  if ! docker run -dit --name "$CONTAINER_NAME" ubuntu:latest; then
    fail "Failed to create container. It may already exist: docker rm $CONTAINER_NAME"
  fi

  echo "Installing basic tools inside container..."
  docker exec "$CONTAINER_NAME" bash -c "apt-get update && apt-get install -y curl git wget sudo"

  echo "✅ Ubuntu container '$CONTAINER_NAME' is running."
  echo "Run: docker exec -it $CONTAINER_NAME bash"
}

# ── 10) Create VM (KVM / VirtualBox) ────────────────────────

function create_vm() {
  banner "Create VM (KVM / VirtualBox)"

  echo "This is a guided helper for creating a VM."
  echo

  read -p "ISO path (e.g., ~/Downloads/ubuntu-22.04.iso): " ISO_PATH
  ISO_PATH="${ISO_PATH/#\~/$HOME}"
  [[ -z "$ISO_PATH" || ! -f "$ISO_PATH" ]] && fail "ISO file not found: $ISO_PATH"

  read -p "VM name (default: dev-vm): " VM_NAME
  VM_NAME="${VM_NAME:-dev-vm}"

  read -p "RAM in MB (default: 2048): " RAM
  RAM="${RAM:-2048}"

  read -p "Disk size in GB (default: 20): " DISK_SIZE
  DISK_SIZE="${DISK_SIZE:-20}"

  echo
  echo "Choose hypervisor:"
  echo "  1) VirtualBox (vboxmanage)"
  echo "  2) KVM (virt-install)"
  read -p "Option (1-2): " HV_OPT

  case "$HV_OPT" in
    1)
      if ! command -v VBoxManage &>/dev/null; then
        fail "VirtualBox (VBoxManage) is not installed."
      fi
      echo "🚀 Creating VirtualBox VM: $VM_NAME"
      VBoxManage createvm --name "$VM_NAME" --ostype "Ubuntu_64" --register
      VBoxManage modifyvm "$VM_NAME" --memory "$RAM" --cpus 2 --nic1 nat
      VBoxManage createhd --filename "$VM_NAME.vdi" --size "$((DISK_SIZE * 1024))"
      VBoxManage storagectl "$VM_NAME" --name "SATA Controller" --add sata --controller IntelAhci
      VBoxManage storageattach "$VM_NAME" --storagectl "SATA Controller" --port 0 --device 0 --type hdd --medium "$VM_NAME.vdi"
      VBoxManage storagectl "$VM_NAME" --name "IDE Controller" --add ide
      VBoxManage storageattach "$VM_NAME" --storagectl "IDE Controller" --port 0 --device 0 --type dvddrive --medium "$ISO_PATH"
      echo "✅ VirtualBox VM '$VM_NAME' created."
      echo "Run: VBoxManage startvm $VM_NAME"
      ;;
    2)
      if ! command -v virt-install &>/dev/null; then
        fail "KVM (virt-install) is not installed."
      fi
      echo "🚀 Creating KVM VM: $VM_NAME"
      virt-install \
        --name "$VM_NAME" \
        --ram "$RAM" \
        --vcpus 2 \
        --disk size="$DISK_SIZE" \
        --cdrom "$ISO_PATH" \
        --os-variant ubuntu22.04 \
        --network network=default \
        --graphics vnc \
        --noautoconsole
      echo "✅ KVM VM '$VM_NAME' created."
      echo "Run: virsh start $VM_NAME"
      ;;
    *)
      fail "Invalid option: $HV_OPT"
      ;;
  esac
}

# ── 12) Instant Project from Template ────────────────────────

function template_gallery() {
  banner "Instant Project from Template"

  echo "Select a project template:"
  echo
  echo "  1) Fullstack SaaS       (Next.js frontend + FastAPI backend + Stripe)"
  echo "  2) AI Agent Lab         (Python + LangChain + FastAPI)"
  echo "  3) Static Portfolio     (HTML/CSS/JS - Vercel-ready)"
  echo "  4) React Dashboard      (React + Vite + TailwindCSS)"
  echo "  5) API Microservice     (FastAPI + Docker + CI/CD)"
  echo
  read -p "Template (1-5): " tpl

  read -p "Project name: " PROJECT_NAME
  [[ -z "$PROJECT_NAME" ]] && fail "Project name is required."

  read -p "Directory (default: ./$PROJECT_NAME): " DIR
  DIR="${DIR:-./$PROJECT_NAME}"

  case "$tpl" in
    1) create_template_fullstack_saas "$DIR" "$PROJECT_NAME" ;;
    2) create_template_ai_agent "$DIR" "$PROJECT_NAME" ;;
    3) create_template_static_portfolio "$DIR" "$PROJECT_NAME" ;;
    4) create_template_react_dashboard "$DIR" "$PROJECT_NAME" ;;
    5) create_template_api_microservice "$DIR" "$PROJECT_NAME" ;;
    *) fail "Invalid template: $tpl" ;;
  esac

  echo
  echo "📦 Project '$PROJECT_NAME' created at $DIR"
  echo

  read -p "Initialize git repo? (Y/n) " do_git
  if [[ ! "$do_git" =~ ^[Nn]$ ]]; then
    cd "$DIR"
    git init
    git add .
    git commit -m "Initial commit from template"
    echo "✅ Git repo initialized."
  fi

  read -p "Deploy now? (vercel/render/docker/skip): " deploy_target
  case "$deploy_target" in
    vercel)
      if command -v vercel &>/dev/null; then
        cd "$DIR"
        echo "🚀 Deploying to Vercel..."
        vercel --yes || warn "Vercel deploy failed. Run 'vercel' manually."
      else
        warn "Vercel CLI not installed. Run: npm install -g vercel"
      fi
      ;;
    render)
      echo "🚀 To deploy to Render:"
      echo "  1) Push to GitHub: cd $DIR && git remote add origin <your-repo-url> && git push -u origin main"
      echo "  2) Connect repo in Render dashboard"
      ;;
    docker)
      if command -v docker &>/dev/null; then
        cd "$DIR"
        if [ -f "Dockerfile" ]; then
          echo "🚀 Building Docker image..."
          docker build -t "$PROJECT_NAME" . || warn "Docker build failed."
          echo "🚀 Running container..."
          docker run -d -p 3000:3000 --name "$PROJECT_NAME" "$PROJECT_NAME" || warn "Docker run failed."
          echo "✅ Running at http://localhost:3000"
        else
          warn "No Dockerfile in template. Skipping Docker deploy."
        fi
      else
        warn "Docker not installed."
      fi
      ;;
    skip|"")
      echo "Skipping deploy."
      ;;
    *)
      echo "Unknown target. Skipping deploy."
      ;;
  esac

  echo
  echo "✅ Template setup complete: $DIR"
}

# ── Template Generators ──────────────────────────────────────

function create_template_fullstack_saas() {
  local dir="$1" name="$2"

  mkdir -p "$dir"/{backend/app/api,backend/app/models,backend/app/core,frontend/src/components,frontend/src/pages,frontend/public}

  cat > "$dir/backend/app/main.py" << 'PYEOF'
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

app = FastAPI(title="SaaS API", version="1.0.0")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["http://localhost:3000"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

@app.get("/api/v1/health")
def health():
    return {"status": "ok"}

@app.get("/api/v1/")
def root():
    return {"message": "SaaS API is running"}
PYEOF

  cat > "$dir/backend/requirements.txt" << 'EOF'
fastapi>=0.100.0
uvicorn[standard]>=0.23.0
stripe>=5.0.0
python-dotenv>=1.0.0
EOF

  cat > "$dir/backend/Dockerfile" << 'EOF'
FROM python:3.11-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY app/ ./app/
EXPOSE 8000
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]
EOF

  cat > "$dir/frontend/package.json" << JSONEOF
{
  "name": "${name}-frontend",
  "version": "0.1.0",
  "private": true,
  "scripts": {
    "dev": "next dev",
    "build": "next build",
    "start": "next start"
  },
  "dependencies": {
    "next": "^14.0.0",
    "react": "^18.0.0",
    "react-dom": "^18.0.0"
  }
}
JSONEOF

  cat > "$dir/frontend/src/pages/index.js" << JSEOF
export default function Home() {
  return (
    <div style={{ padding: '2rem', fontFamily: 'sans-serif' }}>
      <h1>${name}</h1>
      <p>Fullstack SaaS - Next.js + FastAPI + Stripe</p>
      <p>Backend: <a href="http://localhost:8000/api/v1/health">API Health Check</a></p>
    </div>
  );
}
JSEOF

  cat > "$dir/.env.example" << 'EOF'
STRIPE_API_KEY=sk_test_your_key_here
STRIPE_WEBHOOK_SECRET=whsec_your_secret_here
DATABASE_URL=sqlite:///./app.db
FRONTEND_URL=http://localhost:3000
EOF

  cat > "$dir/docker-compose.yml" << YMLEOF
version: "3.8"
services:
  backend:
    build: ./backend
    ports:
      - "8000:8000"
    env_file: .env
  frontend:
    build: ./frontend
    ports:
      - "3000:3000"
    depends_on:
      - backend
YMLEOF

  cat > "$dir/README.md" << MDEOF
# ${name}

Fullstack SaaS: Next.js + FastAPI + Stripe

## Quickstart

\`\`\`bash
# Backend
cd backend && pip install -r requirements.txt && uvicorn app.main:app --reload

# Frontend
cd frontend && npm install && npm run dev
\`\`\`

## Deploy

- **Frontend** -> Vercel
- **Backend** -> Render / Docker
MDEOF

  echo "  Created: Fullstack SaaS (Next.js + FastAPI + Stripe)"
}

function create_template_ai_agent() {
  local dir="$1" name="$2"

  mkdir -p "$dir"/{agents,tools,api,data}

  cat > "$dir/api/main.py" << 'PYEOF'
from fastapi import FastAPI

app = FastAPI(title="AI Agent Lab", version="1.0.0")

@app.get("/api/v1/health")
def health():
    return {"status": "ok"}

@app.get("/api/v1/agent/run")
def run_agent():
    return {"message": "Agent endpoint - implement your agent logic here"}
PYEOF

  cat > "$dir/agents/base_agent.py" << 'PYEOF'
"""Base agent class for building AI agents."""

class BaseAgent:
    def __init__(self, name, model="gpt-4"):
        self.name = name
        self.model = model
        self.tools = []

    def add_tool(self, tool):
        self.tools.append(tool)

    def run(self, prompt):
        raise NotImplementedError("Subclasses must implement run()")
PYEOF

  cat > "$dir/agents/research_agent.py" << 'PYEOF'
"""Example research agent using LangChain."""
from base_agent import BaseAgent

class ResearchAgent(BaseAgent):
    def __init__(self):
        super().__init__(name="ResearchAgent")

    def run(self, prompt):
        return f"Research result for: {prompt}"
PYEOF

  cat > "$dir/requirements.txt" << 'EOF'
fastapi>=0.100.0
uvicorn[standard]>=0.23.0
langchain>=0.1.0
langchain-openai>=0.0.5
python-dotenv>=1.0.0
EOF

  cat > "$dir/.env.example" << 'EOF'
OPENAI_API_KEY=sk-your-key-here
LANGCHAIN_TRACING_V2=false
EOF

  cat > "$dir/Dockerfile" << 'EOF'
FROM python:3.11-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY . .
EXPOSE 8000
CMD ["uvicorn", "api.main:app", "--host", "0.0.0.0", "--port", "8000"]
EOF

  cat > "$dir/README.md" << MDEOF
# ${name}

AI Agent Lab: Python + LangChain + FastAPI

## Quickstart

\`\`\`bash
pip install -r requirements.txt
cp .env.example .env  # Add your API keys
uvicorn api.main:app --reload
\`\`\`
MDEOF

  echo "  Created: AI Agent Lab (Python + LangChain + FastAPI)"
}

function create_template_static_portfolio() {
  local dir="$1" name="$2"

  mkdir -p "$dir"/{css,js,images}

  cat > "$dir/index.html" << HTMLEOF
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>${name}</title>
  <link rel="stylesheet" href="css/style.css">
</head>
<body>
  <header>
    <nav>
      <a href="#" class="logo">${name}</a>
      <div class="nav-links">
        <a href="#about">About</a>
        <a href="#projects">Projects</a>
        <a href="#contact">Contact</a>
      </div>
    </nav>
  </header>
  <main>
    <section id="hero">
      <h1>Welcome to ${name}</h1>
      <p>A modern portfolio built with pure HTML, CSS, and JavaScript.</p>
    </section>
    <section id="about">
      <h2>About</h2>
      <p>Add your bio here.</p>
    </section>
    <section id="projects">
      <h2>Projects</h2>
      <div class="project-grid">
        <div class="project-card"><h3>Project 1</h3><p>Description here.</p></div>
        <div class="project-card"><h3>Project 2</h3><p>Description here.</p></div>
      </div>
    </section>
    <section id="contact">
      <h2>Contact</h2>
      <p>Email: <a href="mailto:you@example.com">you@example.com</a></p>
    </section>
  </main>
  <footer><p>${name} - $(date +%Y)</p></footer>
  <script src="js/main.js"></script>
</body>
</html>
HTMLEOF

  cat > "$dir/css/style.css" << 'CSSEOF'
* { margin: 0; padding: 0; box-sizing: border-box; }
body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; line-height: 1.6; color: #333; }
header { background: #1a1a2e; padding: 1rem 2rem; }
nav { display: flex; justify-content: space-between; align-items: center; max-width: 1200px; margin: 0 auto; }
.logo { color: #e94560; font-size: 1.5rem; font-weight: bold; text-decoration: none; }
.nav-links a { color: #eee; text-decoration: none; margin-left: 1.5rem; }
.nav-links a:hover { color: #e94560; }
main { max-width: 1200px; margin: 0 auto; padding: 2rem; }
section { margin: 3rem 0; }
h1 { font-size: 2.5rem; margin-bottom: 1rem; }
h2 { font-size: 2rem; margin-bottom: 1rem; color: #1a1a2e; }
.project-grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(300px, 1fr)); gap: 1.5rem; }
.project-card { background: #f8f9fa; border-radius: 8px; padding: 1.5rem; border: 1px solid #dee2e6; }
.project-card h3 { color: #e94560; margin-bottom: 0.5rem; }
footer { text-align: center; padding: 2rem; background: #1a1a2e; color: #eee; margin-top: 3rem; }
#hero { text-align: center; padding: 4rem 0; }
CSSEOF

  cat > "$dir/js/main.js" << 'JSEOF'
document.querySelectorAll('a[href^="#"]').forEach(anchor => {
  anchor.addEventListener('click', function(e) {
    e.preventDefault();
    const target = document.querySelector(this.getAttribute('href'));
    if (target) target.scrollIntoView({ behavior: 'smooth' });
  });
});
JSEOF

  echo "  Created: Static Portfolio (HTML/CSS/JS - Vercel-ready)"
}

function create_template_react_dashboard() {
  local dir="$1" name="$2"

  mkdir -p "$dir"/src/{components,pages,hooks,utils}
  mkdir -p "$dir"/public

  cat > "$dir/package.json" << JSONEOF
{
  "name": "${name}",
  "private": true,
  "version": "0.1.0",
  "type": "module",
  "scripts": {
    "dev": "vite",
    "build": "vite build",
    "preview": "vite preview"
  },
  "dependencies": {
    "react": "^18.2.0",
    "react-dom": "^18.2.0",
    "react-router-dom": "^6.20.0"
  },
  "devDependencies": {
    "@vitejs/plugin-react": "^4.2.0",
    "autoprefixer": "^10.4.16",
    "postcss": "^8.4.32",
    "tailwindcss": "^3.4.0",
    "vite": "^5.0.0"
  }
}
JSONEOF

  cat > "$dir/vite.config.js" << 'JSEOF'
import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';
export default defineConfig({
  plugins: [react()],
  server: { port: 3000 },
});
JSEOF

  cat > "$dir/tailwind.config.js" << 'JSEOF'
export default {
  content: ["./index.html", "./src/**/*.{js,jsx}"],
  theme: { extend: {} },
  plugins: [],
};
JSEOF

  cat > "$dir/postcss.config.js" << 'JSEOF'
export default {
  plugins: { tailwindcss: {}, autoprefixer: {} },
};
JSEOF

  cat > "$dir/index.html" << HTMLEOF
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>${name}</title>
</head>
<body>
  <div id="root"></div>
  <script type="module" src="/src/main.jsx"></script>
</body>
</html>
HTMLEOF

  cat > "$dir/src/main.jsx" << 'JSEOF'
import React from 'react';
import ReactDOM from 'react-dom/client';
import App from './App';
import './index.css';
ReactDOM.createRoot(document.getElementById('root')).render(
  <React.StrictMode><App /></React.StrictMode>
);
JSEOF

  cat > "$dir/src/index.css" << 'CSSEOF'
@tailwind base;
@tailwind components;
@tailwind utilities;
CSSEOF

  cat > "$dir/src/App.jsx" << 'JSEOF'
import { useState } from 'react';
function App() {
  const [count, setCount] = useState(0);
  return (
    <div className="min-h-screen bg-gray-50">
      <nav className="bg-white shadow-sm border-b">
        <div className="max-w-7xl mx-auto px-4 py-3">
          <h1 className="text-xl font-bold text-gray-900">Dashboard</h1>
        </div>
      </nav>
      <main className="max-w-7xl mx-auto px-4 py-8">
        <div className="grid grid-cols-1 md:grid-cols-3 gap-6">
          <div className="bg-white rounded-lg shadow p-6">
            <h3 className="text-sm font-medium text-gray-500">Total Users</h3>
            <p className="text-3xl font-bold text-gray-900">1,234</p>
          </div>
          <div className="bg-white rounded-lg shadow p-6">
            <h3 className="text-sm font-medium text-gray-500">Revenue</h3>
            <p className="text-3xl font-bold text-gray-900">$12,345</p>
          </div>
          <div className="bg-white rounded-lg shadow p-6">
            <h3 className="text-sm font-medium text-gray-500">Active Projects</h3>
            <p className="text-3xl font-bold text-gray-900">42</p>
          </div>
        </div>
        <div className="mt-8 bg-white rounded-lg shadow p-6">
          <h2 className="text-lg font-semibold mb-4">Quick Actions</h2>
          <button onClick={() => setCount(c => c + 1)} className="bg-blue-600 text-white px-4 py-2 rounded hover:bg-blue-700">
            Clicked {count} times
          </button>
        </div>
      </main>
    </div>
  );
}
export default App;
JSEOF

  cat > "$dir/README.md" << MDEOF
# ${name}

React Dashboard: Vite + React + TailwindCSS

## Quickstart

\`\`\`bash
npm install
npm run dev
\`\`\`

Open http://localhost:3000
MDEOF

  echo "  Created: React Dashboard (React + Vite + TailwindCSS)"
}

function create_template_api_microservice() {
  local dir="$1" name="$2"

  mkdir -p "$dir"/app/{api,models,core}
  mkdir -p "$dir"/tests

  cat > "$dir/app/main.py" << 'PYEOF'
from fastapi import FastAPI

app = FastAPI(title="API Microservice", version="1.0.0")

@app.get("/api/v1/health")
def health():
    return {"status": "ok", "service": "microservice"}

@app.get("/api/v1/items")
def list_items():
    return {"items": [], "total": 0}
PYEOF

  cat > "$dir/requirements.txt" << 'EOF'
fastapi>=0.100.0
uvicorn[standard]>=0.23.0
python-dotenv>=1.0.0
pytest>=7.0.0
httpx>=0.24.0
EOF

  cat > "$dir/Dockerfile" << 'EOF'
FROM python:3.11-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY . .
EXPOSE 8000
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]
EOF

  cat > "$dir/tests/test_health.py" << 'PYEOF'
from fastapi.testclient import TestClient
from app.main import app

client = TestClient(app)

def test_health():
    response = client.get("/api/v1/health")
    assert response.status_code == 200
    assert response.json()["status"] == "ok"

def test_list_items():
    response = client.get("/api/v1/items")
    assert response.status_code == 200
    assert "items" in response.json()
PYEOF

  cat > "$dir/.env.example" << 'EOF'
DATABASE_URL=sqlite:///./app.db
API_KEY=your-api-key-here
EOF

  mkdir -p "$dir/.github/workflows"
  cat > "$dir/.github/workflows/ci.yml" << 'YAMLEOF'
name: CI
on:
  push:
    branches: [main]
  pull_request:
    branches: [main]
jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-python@v5
        with:
          python-version: "3.11"
      - run: pip install -r requirements.txt
      - run: pytest tests/ -v
YAMLEOF

  cat > "$dir/README.md" << MDEOF
# ${name}

API Microservice: FastAPI + Docker + CI/CD

## Quickstart

\`\`\`bash
pip install -r requirements.txt
uvicorn app.main:app --reload
\`\`\`

## Test
\`\`\`bash
pytest tests/ -v
\`\`\`

## Docker
\`\`\`bash
docker build -t ${name} .
docker run -p 8000:8000 ${name}
\`\`\`
MDEOF

  echo "  Created: API Microservice (FastAPI + Docker + CI/CD)"
}

# ── 13) Repair All ───────────────────────────────────────────

function repair_all() {
  banner "Repair All: Fix Missing & Broken Dependencies"

  echo "Scanning dependencies..."
  echo

  local pkg_mgr
  pkg_mgr=$(detect_pkg_manager)
  local fixed=0
  local failed=0

  if [[ "$(uname)" == "Darwin" ]] && ! command -v brew &>/dev/null; then
    echo "[FIX] Installing Homebrew..."
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" || warn "Homebrew install failed"
    pkg_mgr="brew"
  fi

  if ! command -v git &>/dev/null; then
    echo "[FIX] Installing git..."
    case "$pkg_mgr" in
      brew) brew install git && ((fixed++)) || ((failed++)) ;;
      apt)  sudo apt-get install -y git && ((fixed++)) || ((failed++)) ;;
      *)    echo "  [SKIP] Cannot auto-install git"; ((failed++)) ;;
    esac
  fi

  if ! command -v curl &>/dev/null; then
    echo "[FIX] Installing curl..."
    case "$pkg_mgr" in
      brew) brew install curl && ((fixed++)) || ((failed++)) ;;
      apt)  sudo apt-get install -y curl && ((fixed++)) || ((failed++)) ;;
      *)    echo "  [SKIP] Cannot auto-install curl"; ((failed++)) ;;
    esac
  fi

  if ! command -v node &>/dev/null; then
    echo "[FIX] Installing Node.js..."
    case "$pkg_mgr" in
      brew) brew install node && ((fixed++)) || ((failed++)) ;;
      apt)  curl -fsSL https://deb.nodesource.com/setup_lts.x | sudo -E bash - && sudo apt-get install -y nodejs && ((fixed++)) || ((failed++)) ;;
      *)    echo "  [SKIP] Install Node.js from https://nodejs.org"; ((failed++)) ;;
    esac
  fi

  if ! command -v python3 &>/dev/null; then
    echo "[FIX] Installing Python 3..."
    case "$pkg_mgr" in
      brew) brew install python3 && ((fixed++)) || ((failed++)) ;;
      apt)  sudo apt-get install -y python3 python3-pip && ((fixed++)) || ((failed++)) ;;
      *)    echo "  [SKIP] Install Python from https://python.org"; ((failed++)) ;;
    esac
  fi

  if ! command -v docker &>/dev/null; then
    echo "[FIX] Installing Docker..."
    case "$pkg_mgr" in
      brew) brew install --cask docker && ((fixed++)) || ((failed++)) ;;
      *)    echo "  [SKIP] Install Docker from https://docs.docker.com/get-docker/"; ((failed++)) ;;
    esac
  fi

  if ! command -v vercel &>/dev/null; then
    if command -v npm &>/dev/null; then
      echo "[FIX] Installing Vercel CLI..."
      npm install -g vercel && ((fixed++)) || ((failed++))
    else
      echo "  [SKIP] npm not available for Vercel CLI"; ((failed++))
    fi
  fi

  if ! command -v gh &>/dev/null; then
    echo "[FIX] Installing GitHub CLI..."
    case "$pkg_mgr" in
      brew) HOMEBREW_NO_AUTO_UPDATE=1 brew install gh && ((fixed++)) || ((failed++)) ;;
      apt)  curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg | sudo dd of=/usr/share/keyrings/githubcli-archive-keyring.gpg 2>/dev/null && echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" | sudo tee /etc/apt/sources.list.d/github-cli.list > /dev/null && sudo apt-get update && sudo apt-get install -y gh && ((fixed++)) || ((failed++)) ;;
      *)    echo "  [SKIP] Install gh from https://cli.github.com"; ((failed++)) ;;
    esac
  fi

  if command -v VBoxManage &>/dev/null; then
    local vbox_ver
    vbox_ver=$(VBoxManage --version 2>&1)
    if echo "$vbox_ver" | grep -qi "no such file\|not found\|error"; then
      echo "[FIX] VirtualBox binary found but broken."
      case "$pkg_mgr" in
        brew)
          echo "  Reinstalling VirtualBox..."
          brew uninstall --cask virtualbox 2>/dev/null
          brew install --cask virtualbox && ((fixed++)) || ((failed++))
          ;;
        *)
          echo "  [SKIP] Reinstall VirtualBox from https://www.virtualbox.org"
          ((failed++))
          ;;
      esac
    fi
  fi

  echo
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  echo " Repair Summary: $fixed fixed, $failed could not be auto-fixed"
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

  echo
  AUDIT_LOG=()
  check_command "bash"    "bash"
  check_command "git"     "git"
  check_command "curl"    "curl"
  check_command "node"          "node"            || true
  check_command "npm"           "npm"             || true
  check_command "python3"       "python3"         || true
  check_command "pip3"          "pip3"            || true
  check_command "docker"        "docker"          || true
  check_command "vercel"        "vercel CLI"      || true
  check_command "gh"            "GitHub CLI (gh)" || true
  check_command "VBoxManage"    "VirtualBox"      || true
  check_command "virt-install"  "KVM virt-install" || true
  print_audit_table
}

# ── Entry Point ──────────────────────────────────────────────

startup_check
main_menu
