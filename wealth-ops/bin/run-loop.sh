#!/bin/bash
# usage: run-loop.sh <prompt-name> <max-turns> <max-budget-usd>
#
# <max-turns> is accepted for interface stability with the launchd plists
# in scheduling/, but is only passed to `claude` if the installed CLI
# supports --max-turns (some versions don't — see DECISIONS.md). Budget is
# the real backstop either way.
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
PROMPT_NAME="$1"
MAX_TURNS="$2"
MAX_BUDGET="$3"
PROMPT_FILE="$REPO/prompts/$PROMPT_NAME.md"
LOG="$REPO/logs/runs/$(date +%Y-%m-%d)-$PROMPT_NAME.json"
mkdir -p "$REPO/logs/runs"

if [ ! -f "$PROMPT_FILE" ]; then
  echo "MISSING PROMPT FILE: $PROMPT_FILE $(date)" >> "$REPO/logs/failures.log"
  exit 1
fi

cd "$REPO"

CLAUDE_ARGS=(
  -p "$(cat "$PROMPT_FILE")"
  --allowedTools "Read,Write,Edit,WebSearch,WebFetch,Bash(git add *),Bash(git commit *),Bash(git log *),Bash(git status *),Bash(date *),Bash(ls *)"
  --permission-mode acceptEdits
  --max-budget-usd "$MAX_BUDGET"
  --output-format json
)

if claude -p --help 2>&1 | grep -q -- '--max-turns'; then
  CLAUDE_ARGS+=(--max-turns "$MAX_TURNS")
fi

claude "${CLAUDE_ARGS[@]}" > "$LOG" 2>&1 || echo "RUN FAILED: $PROMPT_NAME $(date)" >> "$REPO/logs/failures.log"

# Guard against silent empty runs: exit 0 with no commit = failure.
# Scoped to this directory (`-- .`) because wealth-ops lives inside a
# larger repo that may have unrelated commits landing at the same time.
if ! git log --since="2 hours ago" --oneline -- . | grep -q .; then
  echo "SILENT FAILURE (no commit): $PROMPT_NAME $(date)" >> "$REPO/logs/failures.log"
fi
