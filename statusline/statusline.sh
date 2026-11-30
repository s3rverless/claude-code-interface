#!/bin/bash
# Claude Code status line: dir · git · model · context% · rate limit, then
# effort level on its own line, with a cycling kaomoji sprite on the right.
input=$(cat)

MODEL=$(echo "$input" | jq -r '.model.display_name // "?"')
DIR=$(echo "$input" | jq -r '.workspace.current_dir // .cwd // "?"')
CTX_PCT=$(echo "$input" | jq -r '.context_window.used_percentage // 0' | cut -d. -f1)
RATE_PCT=$(echo "$input" | jq -r '.rate_limits.five_hour.used_percentage // empty')
EFFORT=$(echo "$input" | jq -r '.effort.level // empty')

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

BRANCH=""
DIRTY=0
if git -C "$DIR" rev-parse --git-dir > /dev/null 2>&1; then
  BRANCH=$(git -C "$DIR" branch --show-current 2>/dev/null)
  DIRTY=$(git -C "$DIR" status --porcelain 2>/dev/null | wc -l | tr -d ' ')
fi

if [ "$CTX_PCT" -ge 90 ]; then CTX_COLOR="$RED"
elif [ "$CTX_PCT" -ge 70 ]; then CTX_COLOR="$YELLOW"
else CTX_COLOR="$GREEN"; fi

RATE_TEXT=""
RATE_TEXT_PLAIN=""
if [ -n "$RATE_PCT" ]; then
  RATE_INT=$(printf '%.0f' "$RATE_PCT")
  if [ "$RATE_INT" -ge 90 ]; then RATE_COLOR="$RED"
  elif [ "$RATE_INT" -ge 70 ]; then RATE_COLOR="$YELLOW"
  else RATE_COLOR="$GREEN"; fi
  RATE_TEXT="${RATE_COLOR}5h ${RATE_INT}%${RESET}"
  RATE_TEXT_PLAIN="5h ${RATE_INT}%"
else
  RATE_TEXT="${GREY}5h n/a${RESET}"
  RATE_TEXT_PLAIN="5h n/a"
fi

# Kaomoji sprite frames: Luffy, Sunny, Jolly Roger, Iron Man.
# Advances by wall-clock time; pair with "refreshInterval" in settings.json
# so it actually cycles while the session sits idle, not just on new messages.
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

LEFT="${LEFT} ${GREY}·${RESET} ${MAGENTA}${MODEL}${RESET} ${GREY}·${RESET} ${CTX_COLOR}ctx ${CTX_PCT}%${RESET} ${GREY}·${RESET} ${RATE_TEXT}"
LEFT_PLAIN="${LEFT_PLAIN} · ${MODEL} · ctx ${CTX_PCT}% · ${RATE_TEXT_PLAIN}"

COLS="${COLUMNS:-80}"
PAD=$(( COLS - ${#LEFT_PLAIN} - ${#SPRITE} - 1 ))
[ "$PAD" -lt 1 ] && PAD=1
printf -v SPACER '%*s' "$PAD" ''

echo -e "${LEFT}${SPACER}${SPRITE_COLOR}${SPRITE}${RESET}"

if [ -n "$EFFORT" ]; then
  echo -e "${BLUE}effort: ${EFFORT}${RESET}"
else
  echo -e "${GREY}effort: n/a${RESET}"
fi
