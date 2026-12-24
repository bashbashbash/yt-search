#!/bin/bash
# run.sh — launch hearth, checking the environment is usable before handing off
# to the app. If it has drifted, offer to re-run setup.sh to repair it.

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VENV="$SCRIPT_DIR/.venv"
PYTHON="$VENV/bin/python3"

YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

# Echo why the environment is unusable, or nothing at all if it is healthy.
# Ordered cheapest-first — this runs on every single launch.
#
# The interpreter check *runs* python rather than testing for its presence.
# Existence is not health: a venv python that is a dangling symlink passes
# every -e/-x test but cannot exec, and every console script in .venv/bin
# inherits that dead interpreter through its shebang.
# A venv built on Python 3.9 runs fine but crashes hearth at import on PEP 604
# union syntax, so a runnable interpreter is not a sufficient check — assert the
# 3.10 floor too, or that crash reaches the end user as a raw traceback.
preflight() {
  [ -d "$VENV" ]               || { echo "no virtual environment"; return; }
  "$PYTHON" -c '' 2>/dev/null  || { echo "venv interpreter is not runnable"; return; }
  "$PYTHON" -c 'import sys; sys.exit(0 if sys.version_info >= (3, 10) else 1)' 2>/dev/null \
    || { echo "venv is on $("$PYTHON" --version 2>&1), but hearth needs 3.10+"; return; }
  [ -e "$VENV/bin/yt-dlp" ]    || { echo "yt-dlp is missing from the venv"; return; }
  [ -f "$SCRIPT_DIR/.player" ] || { echo "no audio player configured"; return; }
}

reason="$(preflight)"

if [ -n "$reason" ]; then
  echo ""
  echo -e "${YELLOW}  ⚠ hearth needs repair:${NC}"
  echo -e "${YELLOW}    $reason${NC}"
  echo ""

  # stdin may not be a terminal (piped input, cron, launched from Finder).
  # Prompting there would either hang forever or silently eat input that was
  # meant for hearth itself.
  if [ ! -t 0 ]; then
    echo -e "${RED}  ✗ Can't ask: no terminal attached.${NC}" >&2
    echo "    Run ./setup.sh to repair, then try again." >&2
    exit 1
  fi

  read -r -p "  Run setup now? (y/n): " answer
  echo ""
  case "$answer" in
    [yY]*) ;;
    *) echo "  Skipped. Run ./setup.sh when you're ready."; exit 1 ;;
  esac

  "$SCRIPT_DIR/setup.sh"

  # Never launch into a half-fixed environment: say what is still wrong.
  reason="$(preflight)"
  if [ -n "$reason" ]; then
    echo -e "${RED}  ✗ Still not working after setup: $reason${NC}" >&2
    exit 1
  fi
fi

# exec so the player inherits our signals directly — Ctrl-C reaches mpv/VLC
# instead of being trapped by an intermediate shell.
exec "$PYTHON" "$SCRIPT_DIR/hearth.py"
