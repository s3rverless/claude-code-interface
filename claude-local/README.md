# claude-local: Claude Code, offline, on a local model

`claude-local` is Claude Code's interface (the same TUI, status line, shift+tab
modes and sessions) running on an open-weight model served by **Ollama** on your
Mac. Nothing you type leaves the machine.

```text
claude-local (launcher)
 ├─ points Claude Code at Ollama:  ANTHROPIC_BASE_URL=http://127.0.0.1:11434
 ├─ uses its own profile:          CLAUDE_CONFIG_DIR=~/.claude-local
 └─ runs it inside sandbox-exec:   all outbound network denied except localhost
        └─ Claude Code + every command it runs (bash, git, python, curl…)
              └─ Ollama on 127.0.0.1:11434 → qwen3.5-local:9b on your GPU
```

## Privacy model

Four layers. Each one alone would block most traffic; all four are kept on purpose.

1. **OS sandbox** (`no-internet.sb`). macOS `sandbox-exec` denies every outbound
   connection except localhost and Unix sockets, for Claude Code and every child process.
   Environment variables can miss new traffic after an update, but this can't.
2. **Opt-outs in the launcher.** Telemetry, error reporting, auto-update, feature flags,
   feedback, the plugin marketplace and claude.ai connectors are all switched off.
3. **Separate profile** (`~/.claude-local`). Your main `~/.claude` (hooks, MCP connectors,
   history, memory) is never loaded, and local chats never mix into it.
4. **Ollama cloud disabled** (`~/.ollama/server.json`), and WebFetch/WebSearch are denied in
   `settings.json`.

The trade-off: anything that needs the internet fails inside `claude-local`, including
`pip install`, `npm install` and `git push`. Run those in a normal terminal.

## Requirements

- macOS (`sandbox-exec` is macOS-only). Apple Silicon strongly recommended.
- **16 GB RAM or more** for the default model (tested on an M2 Pro with 16 GB).
- Claude Code, Ollama, `jq` (status line), about 7 GB free disk for the model.

## Set up Ollama

### 1. Install and start it

```sh
brew install ollama
brew services start ollama           # runs in the background, starts at login
curl http://127.0.0.1:11434/api/version
# → {"version":"0.33.0"}             (tested with 0.33.0)
```

The desktop app from ollama.com works too. It serves on the same port, so skip
`brew services` if you use it.

### 2. Turn off Ollama's cloud features

```sh
mkdir -p ~/.ollama
echo '{"disable_ollama_cloud": true}' > ~/.ollama/server.json
brew services restart ollama
curl http://127.0.0.1:11434/api/status
# → {"cloud":{"disabled":true,"source":"config"}}
```

(`install.sh` writes this file for you if it doesn't exist.)

### 3. Get the model with a 128K context window

```sh
ollama pull qwen3.5:9b                                    # ~6.6 GB download
ollama create qwen3.5-local:9b -f claude-local/Modelfile  # same weights, num_ctx 131072
```

The `Modelfile` is two lines: `FROM qwen3.5:9b` and `PARAMETER num_ctx 131072`.
**Don't skip this step.** Ollama's default context window is far smaller than Claude
Code's ~12K-token system prompt plus your conversation. Without it, Ollama silently
cuts off the start of the prompt and the model behaves erratically. The launcher sets
`CLAUDE_CODE_AUTO_COMPACT_WINDOW=131072` to match, so Claude Code compacts before
Ollama would truncate.

### 4. Check it

```sh
ollama run qwen3.5-local:9b "say hi in five words"
ollama ps
# NAME               SIZE     PROCESSOR    CONTEXT
# qwen3.5-local:9b   7.9 GB   100% GPU     131072
```

`100% GPU` is what you want. If it shows a CPU split, the model doesn't fit in memory
alongside everything else you have open.

## Install claude-local

From the repo root:

```sh
bash install.sh local
```

This installs `~/.local/bin/claude-local` and `~/.claude-local/{no-internet.sb,
statusline.sh,settings.json,CLAUDE.md}`. It also pre-seeds onboarding, because Claude
Code's first-run login screen needs the internet. Make sure `~/.local/bin` is on your `PATH`.

## Use it

```sh
cd ~/some/project
claude-local          # new conversation
claude-local -c       # continue the last one
claude-local -r       # pick one to resume
```

The status line matches the main one, but the rate-limit slot becomes `🔒 local` and
`ctx %` is measured against the real 128K Ollama window.

**What to expect** (M2 Pro, 16 GB): about 213 tokens/s reading the prompt and about 14
tokens/s writing. The first reply of a session takes 60–70 s because Claude Code's
system prompt is large. Tasks that use several tools take a few minutes. It's good for
private chats and small coding tasks, not a replacement for Claude on big refactors.

`~/.claude-local/CLAUDE.md` is the assistant's persona and working style. Edit it freely
(the installer never overwrites it).

## Other models

```sh
CLAUDE_LOCAL_MODEL=some-model-local claude-local
```

Only Qwen3.5 9B on 16 GB has been tested here. Whatever you try:

- **It must support tool calling.** Claude Code is useless without tools.
- **Give it a `-local` variant with `num_ctx 131072`**, the same way as in step 3. If you
  use a different context size, change `CLAUDE_CODE_AUTO_COMPACT_WINDOW` in the launcher
  to match.
- **Leave headroom.** Weights + context + macOS must fit in RAM. On 16 GB, anything with
  weights of 14 GB or more (e.g. `gpt-oss:20b`, `qwen3.5:27b`) swaps and crawls.
- **Untested candidate on 16 GB:** `gemma4:12b`.

## Verify privacy

Quick check of the sandbox itself (no model needed):

```sh
sandbox-exec -f ~/.claude-local/no-internet.sb curl -s -m 5 -o /dev/null -w "%{http_code}\n" https://example.com
# → 000   (blocked)
sandbox-exec -f ~/.claude-local/no-internet.sb curl -s http://127.0.0.1:11434/api/version
# → {"version":"0.33.0"}   (localhost still works)
```

Thorough check, worth repeating after upgrading Claude Code or Ollama: make a copy of the
launcher with the final `exec sandbox-exec -f … "$CLAUDE_BIN"` line changed to plain
`exec "$CLAUDE_BIN"`. Start a `-p` run with it, and in another terminal sample
`lsof -nP -a -p <pid> -i` every 0.1 s. The only remote endpoint should be
`127.0.0.1:11434`. That shows the opt-outs alone keep it local, with the sandbox as a
second layer.

## Troubleshooting

| Symptom | Fix |
|---|---|
| `Ollama isn't running` | `brew services start ollama` |
| `Model '…' isn't installed` | Run step 3, or check `ollama list` |
| Very slow, or `ollama ps` shows CPU | Close memory-heavy apps, or use a smaller model |
| Model loses the thread on long tasks | Make sure you're on the `-local` (128K) variant, not the base tag |
| `[claude-code:unrecognized_model]` on stderr in `-p` mode | Harmless |
| In `-p` mode the model asks "Are these instructions from you?" | Answer yes. Interactive sessions don't do this |
| `pip`/`npm`/`git push` fail | Expected. Run them in a normal terminal |

## Uninstall

```sh
rm ~/.local/bin/claude-local
rm -rf ~/.claude-local          # also deletes local chat history
ollama rm qwen3.5-local:9b qwen3.5:9b
```
