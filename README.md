# hearth

A lightweight CLI tool to search and listen to YouTube audio and live Twitch streams directly in the terminal. No browser, no GUI.

## Requirements

- Python 3.10+
- An audio player: [mpv](https://mpv.io) (recommended), [VLC](https://www.videolan.org), or ffplay
- [`yt-dlp`](https://github.com/yt-dlp/yt-dlp) and [`streamlink`](https://streamlink.github.io) — installed automatically by `setup.sh` into the venv

## Setup

```bash
chmod +x setup.sh run.sh
./setup.sh
```

First-time setup checks dependencies, creates the venv, and installs streamlink.

`setup.sh` is safe to re-run. It selects the newest installed Python that meets
the 3.10 requirement — rather than whatever `python3` resolves to, which on
macOS is often the system 3.9 — and rebuilds the venv if the existing one
cannot run.

## Launch

```bash
./run.sh
```

Run `./run.sh` anytime to launch hearth.

`run.sh` checks the environment before launching. If the venv has gone stale —
a missing interpreter, one older than Python 3.10, or missing `yt-dlp` — it
reports what is wrong and offers to re-run `setup.sh` to repair it.

## Usage

On launch you pick a platform:

```
  hearth
  ───────────────────────────────────────────────
  [1] YouTube
  [2] Twitch  (3 live)
  ───────────────────────────────────────────────
  1-2=select  q=quit
```

**YouTube** — search for audio, browse results, and listen:

| Key | Action |
|---|---|
| `1-5` | Listen to result |
| `h` | View play history |
| `n` / `p` | Next / previous page |
| `s` | New search |
| `q` | Back to platform menu |
| `Ctrl+C` | Stop playback |

**Twitch** — browse followed live channels and listen:

| Key | Action |
|---|---|
| `1-N` | Listen to channel |
| `q` | Back to platform menu |

## History

Play history is stored locally in `.hearth_history.json` (capped at 200 entries, gitignored). The 5 most recent plays appear on startup in the YouTube flow. From the history view you can page through all entries, listen directly from history, or delete all history.

If you're upgrading from the old `yt-search` name, the existing `.yt_search_history.json` file is migrated automatically on first run.

## Twitch setup

Twitch integration shows live channels you follow. It requires a Twitch application for OAuth — no client secret is needed (Device Code Grant flow).

### 1. Register a Twitch app

1. Go to [dev.twitch.tv/console/apps/create](https://dev.twitch.tv/console/apps/create) and create a new application
2. Set the category to any value (e.g. "Other")
3. Set the **Client Type** to **Public**
4. Copy the **Client ID** from the app's manage page

### 2. Create `.twitch_config`

In the repo root:

```json
{
  "client_id": "your_client_id_here"
}
```

### 3. Authorize

On first launch, selecting Twitch displays a code and a URL. Open the URL in any browser, enter the code, and authorize the app. The token is saved to `.twitch_token` and refreshed automatically on future runs.

Both `.twitch_config` and `.twitch_token` are gitignored.

## How it works

**YouTube:** Fetches 25 results in a single `yt-dlp` call using `ytsearch25:`, ranks them locally with a fuzzy scorer (`difflib.SequenceMatcher`) to avoid repeat network requests, then resolves the stream URL on demand when you pick a track. Audio plays via your configured player in headless mode — no window, no browser.

**Twitch:** Queries the Helix API for followed live channels, then resolves the stream URL via `streamlink` when you pick a channel.

## Benchmark

Performance data and the benchmark script live on the [`benchmark`](../../tree/benchmark) branch. See `benchmark.py` there for details and instructions.

## Contributing

`main` is protected: no direct pushes, even from the repo owner — every
change goes through a PR with CI passing. Run once, after `setup.sh`:

```bash
./scripts/install-hooks.sh
```

This installs [gitleaks](https://github.com/gitleaks/gitleaks) and the dev
test dependencies, then points git at the tracked `.githooks/` directory
(`core.hooksPath`), so a plain `.git/hooks` clone doesn't silently skip them:

- **pre-commit** — scans staged changes for secrets, then runs the test suite. Both must pass to commit.
- **pre-push** — refuses a direct push to `main`, then re-scans full history for secrets as a backstop (covers `--no-verify`, or a clone that skipped `install-hooks.sh`).

## Files

| File | Purpose |
|---|---|
| `hearth.py` | CLI entry point — platform menu, search interaction, playback, history |
| `youtube.py` | YouTube data adapter — search, fuzzy ranking, stream URL resolution |
| `twitch.py` | Twitch data adapter — Device Code Grant OAuth, Helix API, followed channels |
| `setup.sh` | Dependency check and venv setup — rebuilds the venv if it is unusable |
| `run.sh` | Launch script — verifies the venv, offers repair, then runs hearth.py |
| `scripts/install-hooks.sh` | One-time dev setup: gitleaks, dev deps, git hooks |
| `.githooks/` | Tracked pre-commit/pre-push hooks (secrets scan, tests, branch guard) |
