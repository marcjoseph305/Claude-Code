#!/bin/bash
# Generates com.wealthops.*.plist from the templates in this directory,
# substituting the real repo path, and loads them with launchctl.
# Run this ON THE MAC MINI, not in a cloud dev container.
set -euo pipefail

SCHED_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$SCHED_DIR/.." && pwd)"
LAUNCH_AGENTS="$HOME/Library/LaunchAgents"

if [[ "$(uname)" != "Darwin" ]]; then
  echo "This installs launchd jobs and only makes sense on macOS. Aborting." >&2
  exit 1
fi

mkdir -p "$LAUNCH_AGENTS" "$REPO/logs/launchd"

# --- auth check -------------------------------------------------------
ENV_BLOCK=""
if [[ -n "${ANTHROPIC_API_KEY:-}" ]]; then
  echo "ANTHROPIC_API_KEY found in current shell env — will NOT bake it into" \
       "the plist (launchd runs won't inherit your shell). Add it to" \
       "~/.wealth-ops.env instead if 'claude' isn't authenticated headlessly." >&2
fi

if claude -p "reply OK" --max-budget-usd 0.01 >/tmp/wealthops-auth-check.out 2>&1; then
  echo "claude CLI runs headlessly without extra env — good."
elif [[ -f "$HOME/.wealth-ops.env" ]]; then
  echo "claude CLI needs env vars; loading from ~/.wealth-ops.env"
  # shellcheck disable=SC1090
  set -a; source "$HOME/.wealth-ops.env"; set +a
  if [[ -n "${ANTHROPIC_API_KEY:-}" ]]; then
    ENV_BLOCK="<key>EnvironmentVariables</key><dict><key>ANTHROPIC_API_KEY</key><string>${ANTHROPIC_API_KEY}</string></dict>"
  fi
else
  cat >&2 <<'EOF'
claude is not authenticated headlessly and there is no ~/.wealth-ops.env
to source ANTHROPIC_API_KEY from. Either:
  - run `claude login` once interactively as this user (if OAuth survives
    into launchd's non-interactive context on this machine), or
  - create ~/.wealth-ops.env (outside this repo, mode 600) with a line
    ANTHROPIC_API_KEY=sk-ant-...
then re-run this script. Aborting without installing anything.
EOF
  exit 1
fi

# --- generate + load ----------------------------------------------------
for job in pipeline-scan adversary sunday-compiler outreach-drafter; do
  TEMPLATE="$SCHED_DIR/com.wealthops.$job.plist.template"
  OUT="$LAUNCH_AGENTS/com.wealthops.$job.plist"
  sed -e "s#{{REPO}}#$REPO#g" -e "s#{{ENV_BLOCK}}#$ENV_BLOCK#g" "$TEMPLATE" > "$OUT"
  launchctl unload "$OUT" 2>/dev/null || true
  launchctl load "$OUT"
  echo "loaded $OUT"
done

echo "---"
launchctl list | grep wealthops || echo "WARNING: nothing showed up under wealthops"
