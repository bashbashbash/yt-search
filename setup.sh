#!/bin/bash
# setup.sh — sets up and runs hearth.py
# Run once to set up, then again anytime to launch

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VENV="$SCRIPT_DIR/.venv"
PYTHON="$VENV/bin/python3"
PIP="$VENV/bin/pip"

# ─── Colors ───────────────────────────────────────────────────────────────────
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

ok()   { echo -e "${GREEN}  ✔ $1${NC}"; }
warn() { echo -e "${YELLOW}  ⚠ $1${NC}"; }
err()  { echo -e "${RED}  ✗ $1${NC}"; exit 1; }
info() { echo -e "  → $1"; }

echo ""
echo "  hearth — setup"
echo "  ─────────────────────────────────"

# ─── 1. Python ────────────────────────────────────────────────────────────────
# hearth uses PEP 604 unions (`dict | None`), so Python 3.10 is a hard floor.
# A bare `python3` cannot be trusted to meet it: macOS ships 3.9 as
# /usr/bin/python3, and Homebrew does not always link an unversioned `python3`,
# so `python3` can resolve to the system 3.9 even with newer pythons installed.
# Building the venv on 3.9 "succeeds" and then crashes at import time, so pick
# the newest interpreter that actually qualifies.
HOST_PYTHON=""
for candidate in python3.14 python3.13 python3.12 python3.11 python3.10 python3; do
  cmd="$(command -v "$candidate" 2>/dev/null)" || continue
  if "$cmd" -c 'import sys; sys.exit(0 if sys.version_info >= (3, 10) else 1)' 2>/dev/null; then
    HOST_PYTHON="$cmd"
    break
  fi
done

if [ -z "$HOST_PYTHON" ]; then
  err "no Python 3.10+ found (hearth needs 3.10 or newer).
    Install one with: brew install python"
fi
ok "python3 found: $("$HOST_PYTHON" --version) — $HOST_PYTHON"

# ─── 2. venv ──────────────────────────────────────────────────────────────────
# Existence is not health. Two ways a present .venv is unusable:
#   1. its python is a dangling symlink — passes -d/-x but cannot exec, and
#      every console script in .venv/bin inherits it through its shebang
#   2. it was built on too old a python — setup "succeeds", then hearth
#      crashes at import on union syntax
# Neither is repairable in place, so report the fault and rebuild.
venv_fault() {
  [ -d "$VENV" ] || return 1
  "$PYTHON" -c '' 2>/dev/null || { echo "interpreter is not runnable"; return 0; }
  "$PYTHON" -c 'import sys; sys.exit(0 if sys.version_info >= (3, 10) else 1)' 2>/dev/null \
    || { echo "was built on $("$PYTHON" --version 2>&1), which is below 3.10"; return 0; }
  return 1
}

if fault="$(venv_fault)"; then
  warn "venv $fault — rebuilding"
  rm -rf "$VENV"
fi

if [ ! -d "$VENV" ]; then
  info "Creating virtual environment..."
  "$HOST_PYTHON" -m venv "$VENV"
  ok "venv created at .venv"
else
  ok "venv already exists"
fi

# `-m venv` faithfully reproduces a broken base interpreter, so a brand new venv
# can be born dead. Name the real cause instead of looping on rebuilds.
if ! "$PYTHON" -c '' 2>/dev/null; then
  BASE="$("$HOST_PYTHON" -c 'import sys; print(sys._base_executable)' 2>/dev/null || echo 'unknown')"
  err "venv was created, but its python does not run.
    Its base python points at: $BASE
    That path is missing, so every venv built from it is broken too.
    On Homebrew this means the python keg is unlinked. Repair it with:
      brew link python@3.14"
fi

# ─── 3. streamlink (pip into venv) ────────────────────────────────────────────
if "$VENV/bin/streamlink" --version &>/dev/null; then
  ok "streamlink found: $("$VENV/bin/streamlink" --version-check 2>/dev/null || "$VENV/bin/streamlink" --version 2>&1 | head -1)"
else
  info "Installing streamlink into venv..."
  "$PIP" install --quiet streamlink
  ok "streamlink installed"
fi

# ─── 4. yt-dlp (pip into venv) ────────────────────────────────────────────────
if "$VENV/bin/yt-dlp" --version &>/dev/null; then
  ok "yt-dlp found: $("$VENV/bin/yt-dlp" --version)"
else
  info "Installing yt-dlp into venv..."
  "$PIP" install --quiet yt-dlp
  ok "yt-dlp installed: $("$VENV/bin/yt-dlp" --version)"
fi

# ─── 5. Audio player ──────────────────────────────────────────────────────────
PLAYER=""

# Check mpv (system or symlinked from app)
if command -v mpv &>/dev/null; then
  PLAYER="mpv"
  ok "player: mpv ($(which mpv))"

# Check VLC app bundle
elif [ -f "/Applications/VLC.app/Contents/MacOS/VLC" ]; then
  PLAYER="vlc"
  ok "player: VLC (app bundle)"

# Check ffplay
elif command -v ffplay &>/dev/null; then
  PLAYER="ffplay"
  ok "player: ffplay"

else
  echo ""
  warn "No audio player found. Choose an option:"
  echo ""
  echo "  [1] Download mpv from GitHub (recommended, no compilation)"
  echo "      After install, symlink it:"
  echo "      ln -s /Applications/mpv.app/Contents/MacOS/mpv /usr/local/bin/mpv"
  echo ""
  echo "  [2] Download VLC from https://www.videolan.org"
  echo "      No extra steps needed after install."
  echo ""
  echo "  Then re-run this script."
  echo ""
  exit 1
fi

# ─── 6. Patch player into script ──────────────────────────────────────────────
# Write a small player config file the python script can read
cat > "$SCRIPT_DIR/.player" <<EOF
$PLAYER
EOF
ok "player config written"

# ─── Done ─────────────────────────────────────────────────────────────────────
echo ""
echo "  ─────────────────────────────────"
echo "  Setup complete."
echo "  Run ./run.sh to launch hearth."
echo "  ─────────────────────────────────"
echo ""