#!/usr/bin/env bash
set -euo pipefail

export PATH="$HOME/.local/share/mise/shims:$HOME/.local/bin:$HOME/.npm-global/bin:$HOME/.local/share/pnpm/bin:$HOME/.bun/bin:$PATH:/usr/local/bin:/usr/bin"

FORCE=0
INTERVAL_HOURS=24

while [ $# -gt 0 ]; do
  case "$1" in
    --force)
      FORCE=1
      shift
      ;;
    --interval-hours)
      if [ $# -ge 2 ] && [[ "$2" =~ ^[0-9]+$ ]] && [ "$2" -ge 1 ]; then
        INTERVAL_HOURS="$2"
      fi
      shift 2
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

TOKSCALE_CMD="$(command -v tokscale)"
RESOLVED_BIN="$(readlink -f "$TOKSCALE_CMD" 2>/dev/null || printf '%s' "$TOKSCALE_CMD")"

PM=""
case "$RESOLVED_BIN" in
  */.bun/*)
    if command -v bun >/dev/null 2>&1; then PM="bun"; fi
    ;;
  */pnpm/*)
    if command -v pnpm >/dev/null 2>&1; then PM="pnpm"; fi
    ;;
  *node_modules*|*npm*)
    if command -v npm >/dev/null 2>&1; then PM="npm"; fi
    ;;
esac

if [ -z "$PM" ]; then
  printf '%s\n' "$NOW_TS" > "$STAMP_FILE"
  printf '{"status":"unsupported","current":"%s","message":"Managed outside npm/pnpm/bun"}\n' "$CURRENT_VER"
  exit 0
fi

LATEST_VER=""
if command -v curl >/dev/null 2>&1; then
  RESP="$(curl -fsSL --max-time 10 --max-filesize 262144 "https://registry.npmjs.org/tokscale/latest" 2>/dev/null || true)"
  if [ -n "$RESP" ]; then
    if command -v node >/dev/null 2>&1; then
      LATEST_VER="$(printf '%s' "$RESP" | node -e 'try{const d=JSON.parse(require("fs").readFileSync(0,"utf8"));if(d&&typeof d.version==="string")process.stdout.write(d.version)}catch{}' 2>/dev/null || true)"
    elif command -v jq >/dev/null 2>&1; then
      LATEST_VER="$(printf '%s' "$RESP" | jq -r '.version // empty' 2>/dev/null || true)"
    elif command -v python3 >/dev/null 2>&1; then
      LATEST_VER="$(printf '%s' "$RESP" | python3 -c 'import sys,json; d=json.load(sys.stdin); v=d.get("version",""); print(v if isinstance(v,str) else "", end="")' 2>/dev/null || true)"
    fi
  fi
elif command -v npm >/dev/null 2>&1; then
  LATEST_VER="$(npm view tokscale version 2>/dev/null | tr -d '\r\n' || true)"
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

UPGRADE_OK=0
case "$PM" in
  npm)
    if timeout 120s npm install -g tokscale@latest >/dev/null 2>&1; then UPGRADE_OK=1; fi
    ;;
  pnpm)
    if timeout 120s pnpm add -g tokscale@latest >/dev/null 2>&1; then UPGRADE_OK=1; fi
    ;;
  bun)
    if timeout 120s bun add -g tokscale@latest >/dev/null 2>&1; then UPGRADE_OK=1; fi
    ;;
esac

if [ "$UPGRADE_OK" -eq 1 ]; then
  NEW_VER="$(tokscale --version 2>/dev/null | awk '{print $NF}' | tr -d '\r' || true)"
  if ! [[ "$NEW_VER" =~ $SEMVER_RE ]]; then
    NEW_VER="$LATEST_VER"
  fi
  printf '{"status":"updated","previous":"%s","current":"%s","latest":"%s","manager":"%s"}\n' "$CURRENT_VER" "$NEW_VER" "$LATEST_VER" "$PM"
else
  printf '{"status":"error","current":"%s","latest":"%s","manager":"%s","message":"Upgrade failed"}\n' "$CURRENT_VER" "$LATEST_VER" "$PM"
fi
