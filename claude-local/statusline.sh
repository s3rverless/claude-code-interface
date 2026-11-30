#!/bin/bash
# claude-local status line — same look as the main one, but the rate-limit slot
# becomes a lock showing the session is local-only, and ctx% is measured
# against the real Ollama window (num_ctx), not Claude's 200K default.
input=$(cat)

MODEL=$(echo "$input" | jq -r '.model.display_name // .model.id // "?"')
DIR=$(echo "$input" | jq -r '.workspace.current_dir // .cwd // "?"')
EFFORT=$(echo "$input" | jq -r '.effort.level // empty')
TOKENS=$(echo "$input" | jq -r '
  (.context_window.current_usage // {}) as $u
  | (($u.input_tokens // 0) + ($u.cache_creation_input_tokens // 0) + ($u.cache_read_input_tokens // 0))')
WINDOW="${CLAUDE_CODE_AUTO_COMPACT_WINDOW:-131072}"
CTX_PCT=$(( ${TOKENS:-0} * 100 / WINDOW ))

RESET='\033[0m'
ORANGE='\033[1;38;5;215m'
TEAL='\033[1;38;5;79m'
MAGENTA='\033[1;38;5;183m'
YELLOW='\033[1;38;5;222m'
GREEN='\033[1;38;5;150m'
RED='\033[1;38;5;210m'
BLUE='\033[1;38;5;111m'
GREY='\033[2;38;5;244m'
GOLD='\033[1;38;5;220m'

DIR_SHORT="${DIR/#$HOME/~}"
MODEL="${MODEL%%:*}"   # qwen3.5-local:9b -> qwen3.5-local

BRANCH=""; DIRTY=0
if git -C "$DIR" rev-parse --git-dir > /dev/null 2>&1; then
  BRANCH=$(git -C "$DIR" branch --show-current 2>/dev/null)
  DIRTY=$(git -C "$DIR" status --porcelain 2>/dev/null | wc -l | tr -d ' ')
fi

if [ "$CTX_PCT" -ge 90 ]; then CTX_COLOR="$RED"
elif [ "$CTX_PCT" -ge 70 ]; then CTX_COLOR="$YELLOW"
else CTX_COLOR="$GREEN"; fi

FRAMES=('(≧▽≦)ノ' '~(˘▿˘)~' '(¬‿¬)☠' '(⌐■_■)')
FRAME_COLORS=("$GOLD" "$TEAL" "$GREY" "$RED")
IDX=$(( ($(date +%s) / 2) % 4 ))
SPRITE="${FRAMES[$IDX]}"
SPRITE_COLOR="${FRAME_COLORS[$IDX]}"

LEFT="${ORANGE}${DIR_SHORT}${RESET}"
LEFT_PLAIN="${DIR_SHORT}"
if [ -n "$BRANCH" ]; then
  if [ "$DIRTY" -gt 0 ]; then
    LEFT="${LEFT} ${GREY}·${RESET} ${TEAL}⎇ ${BRANCH} ${GREY}✗${DIRTY}${RESET}"
    LEFT_PLAIN="${LEFT_PLAIN} · ⎇ ${BRANCH} ✗${DIRTY}"
  else
    LEFT="${LEFT} ${GREY}·${RESET} ${TEAL}⎇ ${BRANCH}${RESET}"
    LEFT_PLAIN="${LEFT_PLAIN} · ⎇ ${BRANCH}"
  fi
fi

LEFT="${LEFT} ${GREY}·${RESET} ${MAGENTA}${MODEL}${RESET} ${GREY}·${RESET} ${CTX_COLOR}ctx ${CTX_PCT}%${RESET} ${GREY}·${RESET} ${GREEN}🔒 local${RESET}"
LEFT_PLAIN="${LEFT_PLAIN} · ${MODEL} · ctx ${CTX_PCT}% · 🔒 local"

COLS="${COLUMNS:-80}"
PAD=$(( COLS - ${#LEFT_PLAIN} - ${#SPRITE} - 2 ))
[ "$PAD" -lt 1 ] && PAD=1
printf -v SPACER '%*s' "$PAD" ''
echo -e "${LEFT}${SPACER}${SPRITE_COLOR}${SPRITE}${RESET}"

if [ -n "$EFFORT" ]; then
  echo -e "${BLUE}effort: ${EFFORT}${RESET} ${GREY}· offline · nothing leaves this Mac${RESET}"
else
  echo -e "${GREY}offline · nothing leaves this Mac${RESET}"
fi
