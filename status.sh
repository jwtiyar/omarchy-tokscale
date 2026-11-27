#!/usr/bin/env bash
set -eo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export PATH="$HOME/.local/share/mise/shims:$HOME/.local/bin:$HOME/.npm-global/bin:$PATH:/usr/local/bin:/usr/bin"

if ! command -v lsof >/dev/null 2>&1 && [ -x "${SCRIPT_DIR}/bin/lsof" ]; then
  export PATH="${SCRIPT_DIR}/bin:${PATH}"
fi

PERIOD="${1:-today}"
case "$PERIOD" in
  week) FLAG="--week" ;;
  month) FLAG="--month" ;;
  all) FLAG="" ;;
  *) FLAG="--today" ;;
esac

if command -v tokscale >/dev/null 2>&1; then
  SYNC_LOCK="${TOKSCALE_CONFIG_DIR:-$HOME/.config/tokscale}/antigravity-cache/sync.lock"
  if [ -f "$SYNC_LOCK" ] && [ -r "$SYNC_LOCK" ]; then
    lock_pid="$(awk 'NR==1 {print $1; exit}' "$SYNC_LOCK" 2>/dev/null || true)"
    if [[ "$lock_pid" =~ ^[0-9]+$ ]] && ! kill -0 "$lock_pid" 2>/dev/null; then
      rm -f "$SYNC_LOCK" 2>/dev/null || true
    fi
  fi
  tokscale antigravity sync >/dev/null 2>&1 || true
  if [ -n "$FLAG" ]; then
    exec tokscale "$FLAG" --json --no-spinner
  else
    exec tokscale --json --no-spinner
  fi
else
  echo '{"error":"tokscale not found in PATH"}'
  exit 1
fi
