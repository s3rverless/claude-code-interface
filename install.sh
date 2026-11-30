#!/usr/bin/env bash
# Install the Claude Code interface add-ons.
#
#   bash install.sh              both: status line + claude-local
#   bash install.sh statusline   only the status line (any OS with bash + jq)
#   bash install.sh local        only claude-local (macOS)
#
# Safe to re-run: files that differ are backed up as <file>.bak-<timestamp> before
# being replaced, and files you're expected to personalize are never overwritten.
# Nothing is downloaded: model pulls are printed for you to run.
set -euo pipefail

REPO="$(cd "$(dirname "$0")" && pwd)"
TS="$(date +%Y%m%d-%H%M%S)"
WHAT="${1:-all}"
MODEL="qwen3.5-local:9b"

say()  { printf '\033[1;36m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!!\033[0m  %s\n' "$*"; }
next() { NEXT+=("$*"); }
tld()  { case "$1" in "$HOME"*) printf '~%s' "${1#"$HOME"}" ;; *) printf '%s' "$1" ;; esac; }
NEXT=()

# Copy src → dst; back up dst first if it exists and differs.
put() {
  local src="$1" dst="$2"
  if [ -f "$dst" ] && cmp -s "$src" "$dst"; then
    say "up to date   $(tld "$dst")"; return
  fi
  if [ -f "$dst" ]; then cp -p "$dst" "$dst.bak-$TS"; warn "backed up    $(tld "$dst").bak-$TS"; fi
  cp "$src" "$dst"
  say "installed    $(tld "$dst")"
}

# Copy src → dst only if dst doesn't exist (user-owned files).
put_once() {
  local src="$1" dst="$2"
  if [ -e "$dst" ]; then say "kept yours   $(tld "$dst")"; return; fi
  cp "$src" "$dst"
  say "installed    $(tld "$dst")"
}

install_statusline() {
  say "Status line"
  if ! command -v jq >/dev/null 2>&1; then
    warn "jq is required for the status line (macOS: brew install jq). Skipping."
    return
  fi
  mkdir -p "$HOME/.claude"
  put "$REPO/statusline/statusline.sh" "$HOME/.claude/statusline-command.sh"
  chmod +x "$HOME/.claude/statusline-command.sh"

  local settings="$HOME/.claude/settings.json"
  local want='{"type":"command","command":"~/.claude/statusline-command.sh","refreshInterval":2}'
  if [ -f "$settings" ]; then
    local have
    have="$(jq -c '.statusLine // empty' "$settings")" || { warn "$settings isn't valid JSON — fix it and re-run."; return; }
    if [ "$have" = "$(jq -c . <<<"$want")" ]; then
      say "up to date   ~/.claude/settings.json (statusLine)"
      return
    fi
    cp -p "$settings" "$settings.bak-$TS"
    warn "backed up    ~/.claude/settings.json.bak-$TS"
    jq --argjson s "$want" '.statusLine = $s' "$settings.bak-$TS" > "$settings"
  else
    jq -n --argjson s "$want" '{statusLine: $s}' > "$settings"
  fi
  say "set          ~/.claude/settings.json → statusLine"
}

install_local() {
  say "claude-local"
  if [ "$(uname -s)" != "Darwin" ] || ! command -v sandbox-exec >/dev/null 2>&1; then
    warn "claude-local needs macOS (it uses sandbox-exec to block the internet). Skipping."
    return
  fi
  command -v jq >/dev/null 2>&1 || warn "jq is missing: claude-local's status line won't render (brew install jq)."

  local dir="$HOME/.claude-local"
  mkdir -p "$dir" "$HOME/.local/bin"
  put      "$REPO/claude-local/claude-local"   "$HOME/.local/bin/claude-local"
  put      "$REPO/claude-local/no-internet.sb" "$dir/no-internet.sb"
  put      "$REPO/claude-local/statusline.sh"  "$dir/statusline.sh"
  put_once "$REPO/claude-local/settings.json"  "$dir/settings.json"
  put_once "$REPO/claude-local/CLAUDE.md"      "$dir/CLAUDE.md"
  chmod +x "$HOME/.local/bin/claude-local" "$dir/statusline.sh"

  # Skip Claude Code's first-run login screen: it needs the internet, which the
  # sandbox blocks, and the API key is already supplied by the launcher.
  if [ ! -e "$dir/.claude.json" ]; then
    local ver=""
    command -v claude >/dev/null 2>&1 && ver="$(claude --version 2>/dev/null | awk '{print $1}')"
    if [ -n "$ver" ]; then
      printf '{\n  "hasCompletedOnboarding": true,\n  "lastOnboardingVersion": "%s"\n}\n' "$ver" > "$dir/.claude.json"
    else
      printf '{\n  "hasCompletedOnboarding": true\n}\n' > "$dir/.claude.json"
    fi
    chmod 600 "$dir/.claude.json"
    say "installed    ~/.claude-local/.claude.json (onboarding pre-seeded)"
  else
    say "kept yours   ~/.claude-local/.claude.json"
  fi

  # Keep Ollama itself local-only too.
  local osrv="$HOME/.ollama/server.json"
  if [ ! -e "$osrv" ]; then
    mkdir -p "$HOME/.ollama"
    printf '{"disable_ollama_cloud": true}\n' > "$osrv"
    say "installed    ~/.ollama/server.json (Ollama cloud disabled)"
    command -v ollama >/dev/null 2>&1 && next "Restart Ollama so it picks up server.json:  brew services restart ollama"
  elif ! grep -q '"disable_ollama_cloud"[[:space:]]*:[[:space:]]*true' "$osrv"; then
    warn "~/.ollama/server.json exists without \"disable_ollama_cloud\": true — see claude-local/README.md"
  else
    say "up to date   ~/.ollama/server.json"
  fi

  case ":$PATH:" in
    *":$HOME/.local/bin:"*) ;;
    *) next "Add ~/.local/bin to your PATH:  echo 'export PATH=\"\$HOME/.local/bin:\$PATH\"' >> ~/.zshrc && exec zsh" ;;
  esac

  command -v claude >/dev/null 2>&1 || [ -x "$HOME/.local/bin/claude" ] \
    || next "Install Claude Code:  curl -fsSL https://claude.ai/install.sh | bash"

  if ! command -v ollama >/dev/null 2>&1; then
    next "Install Ollama and the model — follow claude-local/README.md (\"Set up Ollama\")"
  elif ! curl -sf -m 5 http://127.0.0.1:11434/api/version >/dev/null; then
    next "Start Ollama:  brew services start ollama   (then re-run this to check the model)"
  elif ! curl -sf -m 10 http://127.0.0.1:11434/api/show -d "{\"model\":\"$MODEL\"}" >/dev/null; then
    next "Get the model (~6.6 GB):  ollama pull qwen3.5:9b && ollama create $MODEL -f \"$REPO/claude-local/Modelfile\""
  else
    say "found        Ollama running with $MODEL"
  fi
}

case "$WHAT" in
  all)        install_statusline; echo; install_local ;;
  statusline) install_statusline ;;
  local)      install_local ;;
  *) echo "usage: bash install.sh [all|statusline|local]" >&2; exit 2 ;;
esac

echo
if [ ${#NEXT[@]} -eq 0 ]; then
  case "$WHAT" in
    statusline) say "Done. Restart Claude Code to see the status line." ;;
    local)      say "Done. Run  claude-local  in any project folder." ;;
    *)          say "Done. Restart Claude Code to see the status line; run  claude-local  for the offline agent." ;;
  esac
else
  say "Done. Still to do:"
  for n in "${NEXT[@]}"; do echo "   - $n"; done
fi
