#!/usr/bin/env bash

set -e

TITLE="GitHub Universal Installer"

function fail() {
  echo "❌ $1"
  exit 1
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
  [[ "$confirm" =~ ^[Nn]$ ]] && fail "Cancelled"
}

function ask_github_repo() {
  banner "GitHub Repository"
  read -p "GitHub URL (e.g., https://github.com/you/app): " GITHUB_URL
  GITHUB_URL="${GITHUB_URL%/}"
  [[ -z "$GITHUB_URL" ]] && fail "GitHub URL is required"
  GITHUB_REPO_NAME=$(basename "$GITHUB_URL" ".git")
}

# ① Install on local device
function install_local() {
  ask_github_repo
  read -p "Local directory (default: ./$GITHUB_REPO_NAME): " LOCAL_DIR
  LOCAL_DIR="${LOCAL_DIR:-./$GITHUB_REPO_NAME}"
  [ -d "$LOCAL_DIR" ] && { rm -rf "$LOCAL_DIR"; }

  echo "📂 Cloning $GITHUB_URL to $LOCAL_DIR"
  git clone "$GITHUB_URL" "$LOCAL_DIR"
  echo "✅ Local install complete"
}

# ② Deploy to Vercel
function install_vercel() {
  ask_github_repo
  banner "Deploy to Vercel"
  echo "🚀 Steps:"
  echo "  1) Push repo to GitHub (if not done):"
  echo "     cd $GITHUB_REPO_NAME"
  echo "     git remote add origin git@github.com:.../app.git"
  echo "     git push -u origin main"
  echo
  echo "  2) In Vercel:"
  echo "     - Import repo: $GITHUB_REPO_NAME"
  echo "     - Add env vars: VERCEL_TOKEN, VERCEL_ORG_ID, VERCEL_PROJECT_ID"
  echo "  3) Deploy"
  confirm_continue "Have you pushed the repo (Y/n)?"
  echo "✅ Vercel deployment ready"
}

# ③ Deploy with Docker
function install_docker() {
  ask_github_repo
  read -p "Local directory (default: ./$GITHUB_REPO_NAME): " LOCAL_DIR
  LOCAL_DIR="${LOCAL_DIR:-./$GITHUB_REPO_NAME}"
  [ ! -d "$LOCAL_DIR" ] && git clone "$GITHUB_URL" "$LOCAL_DIR"
  cd "$LOCAL_DIR"

  if [ ! -f "Dockerfile" ]; then
    cat > Dockerfile << 'EOF'
FROM node:18-alpine
WORKDIR /app
COPY package*.json ./
RUN npm install --production
COPY . .
EXPOSE 8080
CMD ["npm", "start"]
EOF
  fi

  echo "🚀 Building Docker image"
  docker build -t "$GITHUB_REPO_NAME" .
  echo "🚀 Running container"
  docker run -d -p 8080:8080 --name "$GITHUB_REPO_NAME" "$GITHUB_REPO_NAME"
  echo "✅ Access: http://localhost:8080"
}

# ④ Deploy to Render
function install_render() {
  ask_github_repo
  read -p "Local directory (default: ./$GITHUB_REPO_NAME): " DIR
  DIR="${DIR:-./$GITHUB_REPO_NAME}"
  [ ! -d "$DIR" ] && git clone "$GITHUB_URL" "$DIR"
  cd "$DIR"

  cat > render.yaml << 'EOF'
services:
  - type: web
    name: $GITHUB_REPO_NAME
    runtime: python
    src: .
    buildCommand: "pip install -r requirements.txt"
    startCommand: "uvicorn platform.fastapi.main:app --host 0.0.0.0 --port \$PORT"
EOF

  git add render.yaml
  git commit -m "Add Render deployment"
  git push origin main

  echo "🚀 In Render:"
  echo "  - New Web Service → import GitHub repo → select $GITHUB_REPO_NAME"
  echo "  - Get URL: https://$GITHUB_REPO_NAME.onrender.com"
  echo "✅ Render backend setup complete"
}

# ⑤ Auto‑generate SaaS app folders (factory style)
function generate_app_folders() {
  banner "Auto‑generate SaaS app folders"
  read -p "App name (default: vision-labs-saas): " APP_NAME
  APP_NAME="${APP_NAME:-vision-labs-saas}"
  read -p "Directory (default: ./$APP_NAME): " DIR
  DIR="${DIR:-./$APP_NAME}"

  mkdir -p "$DIR"/platform/fastapi/api \
            "$DIR/platform/fastapi/core" \
            "$DIR/platform/fastapi/models" \
            "$DIR/ai-agents/agents" \
            "$DIR/platform/frontend/static"

  cat > "$DIR/platform/fastapi/main.py" << 'EOF'
from fastapi import FastAPI
from fastapi.staticfiles import StaticFiles

app = FastAPI()

app.mount("/static", StaticFiles(directory="platform/frontend/static"), name="static")

@app.get("/")
def root():
    return {"message": "Vision‑Labs SaaS is running"}
EOF

  cat > "$DIR/platform/frontend/static/index.html" << 'EOF'
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8" />
  <title>Vision‑Labs SaaS – Demo</title>
</head>
<body>
  <h1>Vision‑Labs SaaS – Demo</h1>
  <p>Base URL: <a href="/static/index.html">Open</a></p>
</body>
</html>
EOF

  mkdir -p "$DIR/.github/workflows"
  cat > "$DIR/.github/workflows/auto-deploy.yml" << 'EOF'
name: Auto‑deploy Vercel + Render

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
                     --token=\${{ secrets.VERCEL_TOKEN }}
      - name: Build project
        run: vercel build --prod --token=\${{ secrets.VERCEL_TOKEN }}
      - name: Deploy to Vercel
        run: vercel deploy --prebuilt --prod --token=\${{ secrets.VERCEL_TOKEN }}
  deploy-backend:
    name: Deploy Backend to Render
    runs-on: ubuntu-latest
    steps:
      - name: Checkout
        uses: actions/checkout@v4
      - name: Deploy to Render
        uses: JorgeLNJunior/render-deploy@v1.4.5
        with:
          service_id: \${{ secrets.RENDER_SERVICE_ID }}
          api_key: \${{ secrets.RENDER_API_KEY }}
          clear_cache: true
          wait_deploy: true
          github_deployment: true
          deployment_environment: "production"
          github_token: \${{ secrets.GITHUB_TOKEN }}
EOF

  echo "✅ App folders created at $DIR"
}

# ⑥ Install via GitHub Actions CI/CD
function install_ci_cd() {
  ask_github_repo
  read -p "Local directory (default: ./$GITHUB_REPO_NAME): " DIR
  DIR="${DIR:-./$GITHUB_REPO_NAME}"
  [ ! -d "$DIR" ] && git clone "$GITHUB_URL" "$DIR"
  cd "$DIR"

  mkdir -p ".github/workflows"
  cp "../examples/vision-labs-saas/.github/workflows/auto-deploy.yml" \
     ".github/workflows/auto-deploy.yml"

  git add ".github/workflows/auto-deploy.yml"
  git commit -m "Add GitHub Actions CI/CD workflow"
  git push origin main

  echo "✅ GitHub Actions CI/CD workflow installed"
}

# ⑦ Main menu
function main_menu() {
  echo
  echo "GitHub Universal Installer (Vercel | Docker | Render | CI/CD)"
  echo "  1) Install on local device"
  echo "  2) Deploy to Vercel"
  echo "  3) Deploy with Docker"
  echo "  4) Deploy to Render"
  echo "  5) Auto‑generate SaaS app folders"
  echo "  6) Install via GitHub Actions CI/CD"
  echo
  read -p "$TITLE> Option (1‑6): " opt

  case "$opt" in
    1) install_local ;;
    2) install_vercel ;;
    3) install_docker ;;
    4) install_render ;;
    5) generate_app_folders ;;
    6) install_ci_cd ;;
    *) fail "Invalid option: $opt" ;;
  esac
}

main_menu