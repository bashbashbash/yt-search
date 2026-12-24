#!/bin/bash
# scripts/install-hooks.sh — one-time setup for contributors.
#
# Separate from setup.sh on purpose: setup.sh provisions hearth for an end
# user who just wants to listen to music (player, yt-dlp, streamlink). This
# provisions the repo for someone committing to it — git hooks, the secrets
# scanner, and the dev-only test dependencies. Neither belongs in the other.

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
VENV="$REPO_ROOT/.venv"
PIP="$VENV/bin/pip"

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

ok()   { echo -e "${GREEN}  ✔ $1${NC}"; }
warn() { echo -e "${YELLOW}  ⚠ $1${NC}"; }
err()  { echo -e "${RED}  ✗ $1${NC}"; exit 1; }
info() { echo -e "  → $1"; }

echo ""
echo "  hearth — dev tooling setup"
echo "  ─────────────────────────────────"

# ─── 1. venv must already exist ────────────────────────────────────────────
if [ ! -x "$VENV/bin/python3" ]; then
  err "no usable venv at .venv — run ./setup.sh first"
fi
ok "venv found"

# ─── 2. dev dependencies (pytest) ──────────────────────────────────────────
if "$VENV/bin/python3" -c "import pytest" &>/dev/null; then
  ok "pytest already installed"
else
  info "Installing dev dependencies..."
  "$PIP" install --quiet -r "$REPO_ROOT/requirements-dev.txt"
  ok "dev dependencies installed"
fi

# ─── 3. gitleaks (secrets scanner, system binary via brew) ─────────────────
if command -v gitleaks &>/dev/null; then
  ok "gitleaks found: $(gitleaks version 2>&1 | head -1)"
else
  if ! command -v brew &>/dev/null; then
    err "gitleaks not found and brew is unavailable. Install gitleaks manually: https://github.com/gitleaks/gitleaks#installing"
  fi
  info "Installing gitleaks..."
  brew install --quiet gitleaks
  ok "gitleaks installed: $(gitleaks version 2>&1 | head -1)"
fi

# ─── 4. point git at the tracked hooks dir ─────────────────────────────────
# Hooks live in .git/hooks by default, which is NOT version-controlled, so
# they don't travel with a clone. Tracking them in .githooks/ and pointing
# core.hooksPath there is what makes `git clone` + this script reproduce the
# same gate on every contributor's machine.
chmod +x "$REPO_ROOT/.githooks/"*
git -C "$REPO_ROOT" config core.hooksPath .githooks
ok "git hooks installed (pre-commit: secrets + tests, pre-push: secrets backstop)"

echo ""
echo "  ─────────────────────────────────"
echo "  Dev tooling ready."
echo "  ─────────────────────────────────"
echo ""
