# Claude Code interface add-ons

Two add-ons for the [Claude Code](https://docs.claude.com/en/docs/claude-code) terminal UI:

1. **A two-line status line** at the bottom of the screen: folder, git branch, model,
   context used, 5-hour rate limit and effort level.
2. **`claude-local`**: the same Claude Code interface running fully offline on a local
   model through Ollama, sandboxed so nothing leaves your Mac.

```sh
git clone https://github.com/s3rverless/claude-code-interface.git
cd claude-code-interface
bash install.sh              # both
bash install.sh statusline   # just the status line
bash install.sh local        # just claude-local (macOS)
```

The installer is safe to re-run. It backs up any file it replaces (`*.bak-<timestamp>`),
never overwrites files you're expected to personalize, and never downloads models for
you. It prints the exact commands instead.

---

## 1. Status line

```text
~/nexus · ⎇ main · Opus 5.5 · ctx 14% · 5h n/a                         (≧▽≦)ノ
effort: xhigh
```

| Segment | Shows | Colour |
|---|---|---|
| `~/nexus` | current folder | orange |
| `⎇ main ✗3` | git branch, plus the number of changed files if any | teal |
| `Opus 5.5` | active model | lavender |
| `ctx 14%` | share of the context window used | green, then yellow at 70%, red at 90% |
| `5h 42%` | 5-hour rate-limit usage (`n/a` when Claude Code doesn't report it) | green, yellow, red |
| `effort: xhigh` | reasoning effort level, on its own line | blue |
| `(≧▽≦)ノ` | a small sprite at the right edge that cycles every 2 s | — |

The "auto mode on (shift+tab to cycle)" line under it is Claude Code's own mode
indicator, not part of this script.

**Requires** `bash` and `jq` (`brew install jq`; recent macOS includes it). `git` is
optional.

**Installs** `~/.claude/statusline-command.sh`, and sets this in `~/.claude/settings.json`:

```json
"statusLine": {
  "type": "command",
  "command": "~/.claude/statusline-command.sh",
  "refreshInterval": 2
}
```

`refreshInterval: 2` makes the bar redraw every 2 seconds, so the sprite and git state
stay current while a session is idle.

To customize it, edit the colours (`ORANGE`, `TEAL`…) or the `FRAMES` sprite list at the
top of `statusline/statusline.sh`, then re-run `bash install.sh statusline`.

---

## 2. claude-local

The Claude Code interface on a local open-weight model (Qwen3.5 9B with a 128K context
by default), served by Ollama on `127.0.0.1`. It's for private conversations and small
coding tasks that must not leave the machine:

- A macOS sandbox blocks all non-localhost traffic, for Claude Code and every command it runs.
- It has its own profile (`~/.claude-local`), so your main setup, connectors and history are never loaded.
- Its status line shows `🔒 local` in place of the rate limit.

**Setup, including Ollama: [claude-local/README.md](claude-local/README.md).**

---

## Repo layout

```text
install.sh                  installer (all | statusline | local)
statusline/statusline.sh    → ~/.claude/statusline-command.sh
claude-local/
  README.md                 Ollama setup, usage, privacy model, troubleshooting
  claude-local              → ~/.local/bin/claude-local   (launcher)
  no-internet.sb            → ~/.claude-local/            (sandbox profile)
  statusline.sh             → ~/.claude-local/            (local variant of the bar)
  settings.json             → ~/.claude-local/            (installed only if missing)
  CLAUDE.md                 → ~/.claude-local/            (persona; installed only if missing)
  Modelfile                 qwen3.5:9b with num_ctx 131072, for `ollama create`
```

## Uninstall

- **Status line:** delete the `statusLine` block from `~/.claude/settings.json` and remove
  `~/.claude/statusline-command.sh`.
- **claude-local:** see the end of [claude-local/README.md](claude-local/README.md).
