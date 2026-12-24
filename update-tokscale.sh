#!/usr/bin/env bash
set -euo pipefail

export PATH="$HOME/.local/share/mise/shims:$HOME/.local/bin:$HOME/.npm-global/bin:$HOME/.local/share/pnpm/bin:$HOME/.bun/bin:$PATH:/usr/local/bin:/usr/bin"

# Check-only: reports whether a newer Tokscale CLI exists. Never downloads or installs anything.

FORCE=0
INTERVAL_HOURS=24

while [ $# -gt 0 ]; do
  case "$1" in
    --force)
      FORCE=1
      shift
      ;;
    --interval-hours)
      if [ $# -ge 2 ]; then
        if [[ "$2" =~ ^[0-9]+$ ]] && [ "$2" -ge 1 ]; then
          INTERVAL_HOURS="$2"
        fi
        shift 2
      else
        shift
      fi
      ;;
    *)
      shift
      ;;
  esac
done

SEMVER_RE='^[0-9]+\.[0-9]+\.[0-9]+([.-][0-9A-Za-z.-]+)?$'

if ! command -v tokscale >/dev/null 2>&1; then
  echo '{"status":"missing"}'
  exit 0
fi

STATE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/omarchy-tokscale"
STAMP_FILE="${STATE_DIR}/last-cli-update-check"
LOCK_FILE="${STATE_DIR}/cli-update.lock"
mkdir -p "$STATE_DIR"

if command -v flock >/dev/null 2>&1; then
  exec 9>"$LOCK_FILE"
  if ! flock -n 9; then
    echo '{"status":"busy"}'
    exit 0
  fi
fi

CURRENT_VER="$(tokscale --version 2>/dev/null | awk '{print $NF}' | tr -d '\r' || true)"
if ! [[ "$CURRENT_VER" =~ $SEMVER_RE ]]; then
  echo '{"status":"error","message":"Unable to detect tokscale version"}'
  exit 0
fi

NOW_TS="$(date +%s)"
if [ "$FORCE" -eq 0 ] && [ -f "$STAMP_FILE" ] && [ -r "$STAMP_FILE" ]; then
  LAST_TS="$(awk 'NR==1 {print $1; exit}' "$STAMP_FILE" 2>/dev/null || true)"
  if [[ "$LAST_TS" =~ ^[0-9]+$ ]]; then
    ELAPSED=$((NOW_TS - LAST_TS))
    LIMIT=$((INTERVAL_HOURS * 3600))
    if [ "$ELAPSED" -ge 0 ] && [ "$ELAPSED" -lt "$LIMIT" ]; then
      printf '{"status":"skipped","current":"%s"}\n' "$CURRENT_VER"
      exit 0
    fi
  fi
fi

LATEST_VER=""
if command -v curl >/dev/null 2>&1; then
  RESP="$(curl -fsL --max-time 10 --max-filesize 262144 "https://registry.npmjs.org/tokscale/latest" || true)"
  if [ -n "$RESP" ]; then
    if command -v jq >/dev/null 2>&1; then
      LATEST_VER="$(printf '%s' "$RESP" | jq -r '.version // empty' 2>/dev/null || true)"
    else
      LATEST_VER="$(printf '%s' "$RESP" | grep -oE '"version":"[^"]+"' | head -n1 | cut -d'"' -f4 || true)"
    fi
  fi
fi

if ! [[ "$LATEST_VER" =~ $SEMVER_RE ]]; then
  printf '{"status":"error","current":"%s","message":"Failed to fetch latest version"}\n' "$CURRENT_VER"
  exit 0
fi

printf '%s\n' "$NOW_TS" > "$STAMP_FILE"

HIGHER_VER="$(printf '%s\n%s\n' "$LATEST_VER" "$CURRENT_VER" | sort -V | tail -n1)"
if [ "$CURRENT_VER" = "$LATEST_VER" ] || [ "$HIGHER_VER" = "$CURRENT_VER" ]; then
  printf '{"status":"up_to_date","current":"%s","latest":"%s"}\n' "$CURRENT_VER" "$LATEST_VER"
  exit 0
fi

printf '{"status":"update_available","current":"%s","latest":"%s"}\n' "$CURRENT_VER" "$LATEST_VER"
