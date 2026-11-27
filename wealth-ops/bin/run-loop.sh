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

HEAD_BEFORE="$(git rev-parse HEAD)"

claude "${CLAUDE_ARGS[@]}" > "$LOG" 2>&1 || echo "RUN FAILED: $PROMPT_NAME $(date)" >> "$REPO/logs/failures.log"

# Guard against silent empty runs: exit 0 with no commit = failure. Compares
# HEAD before/after rather than a `git log --since` time window — the time
# window raced against filesystem/clock granularity in testing and produced
# false positives even when the run committed successfully.
HEAD_AFTER="$(git rev-parse HEAD)"
if [ "$HEAD_BEFORE" = "$HEAD_AFTER" ]; then
  echo "SILENT FAILURE (no commit): $PROMPT_NAME $(date)" >> "$REPO/logs/failures.log"
fi

# The run log is written after the agent's own commit, so commit it here.
git add "$LOG" logs/failures.log 2>/dev/null || git add "$LOG"
git commit -q -m "logs: $PROMPT_NAME run $(date +%Y-%m-%d)" -- logs/ || true
