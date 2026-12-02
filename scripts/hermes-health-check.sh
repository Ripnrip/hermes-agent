#!/usr/bin/env bash
# Daily Hermes health check — runs at midnight via cron.
# IPv4-only checks. Enforces single source of truth for desktop builds.

set -euo pipefail

LOG_FILE="/Users/admin/.hermes/logs/hermes-health.log"
mkdir -p "$(dirname "$LOG_FILE")"

log() {
  echo "[$(date '+%Y-%m-%dT%H:%M:%S')] $*" >> "$LOG_FILE"
}

log "=== HERMES HEALTH CHECK START ==="

# 1. Disk space
DISK_USED=$(df -h / | tail -1 | awk '{print $5}')
DISK_FREE=$(df -h / | tail -1 | awk '{print $4}')
log "DISK: ${DISK_USED} used, ${DISK_FREE} free"

# 2. Gateway health (IPv4 only, port 8642 which is the running gateway)
GATEWAY_OK=$(curl -4 -sS -m 5 http://127.0.0.1:8642/health 2>/dev/null | python3 -c "import sys,json; d=json.load(sys.stdin); print(d.get('status','')=='ok' or d.get('ok',False))" 2>/dev/null || echo "false")
if [[ "$GATEWAY_OK" == "True" ]]; then
  log "GATEWAY: healthy (uptime $(curl -4 -sS -m 5 http://127.0.0.1:8642/health | python3 -c "import sys,json; print(json.load(sys.stdin).get('uptimeSeconds','?'))" 2>/dev/null))"
else
  log "GATEWAY: UNHEALTHY or unreachable (port 8642 IPv4)"
fi

# 3. Qdrant telemetry (IPv4 only)
QDRANT_OK=$(curl -4 -sS -m 8 http://127.0.0.1:6333/collections 2>/dev/null | python3 -c "import sys,json; d=json.load(sys.stdin); print('result' in d or 'collections' in d)" 2>/dev/null || echo "false")
if [[ "$QDRANT_OK" == "True" ]]; then
  log "QDRANT: healthy"
else
  log "QDRANT: UNHEALTHY or unreachable"
fi

# 4. Key processes running
HERMES_PROCS=$(ps aux | rg -v "rg|grep" | rg "hermes|gateway|Electron.app" | wc -l | tr -d ' ')
log "PROCESSES: ${HERMES_PROCS} hermes/gateway/Electron processes"

# 5. Launchd agents loaded
LAUNCHD_HERMES=$(launchctl list 2>/dev/null | rg -c "hermes" || echo "0")
log "LAUNCHD: ${LAUNCHD_HERMES} hermes-related agents loaded"

# 6. Slack AsyncApp fix present?
SLACK_FIX=$(rg -c "name=\"hermes-slack\"" /Users/admin/.hermes/hermes-agent/plugins/platforms/slack/adapter.py 2>/dev/null || echo "0")
if [[ "$SLACK_FIX" -gt 0 ]]; then
  log "FIX: Slack AsyncApp name= present"
else
  log "FIX: Slack AsyncApp name= MISSING — crash-loop risk!"
fi

# 7. Noise fix in desktop bundle?
NOISE_FIX=$(rg -c "__hermesQuietFailure__|AUTO_RECONNECT_BUDGET_MS" /Users/admin/.hermes/hermes-agent/apps/desktop/dist/electron-main.mjs 2>/dev/null || echo "0")
if [[ "$NOISE_FIX" -gt 0 ]]; then
  log "FIX: Desktop noise fix present in bundle"
else
  log "FIX: Desktop noise fix MISSING in bundle — rebuild needed (build-guard.sh)"
fi

# 8. Uncommitted changes?
UNCOMMITTED=$(cd /Users/admin/.hermes/hermes-agent && git status --short 2>/dev/null | wc -l | tr -d ' ')
if [[ "$UNCOMMITTED" -gt 0 ]]; then
  log "GIT: ${UNCOMMITTED} uncommitted files in hermes-agent"
fi

# 9. Stale code detection: running Electron from old checkout?
ELECTRON_PID=$(pgrep -f "Electron.app" 2>/dev/null | head -1)
if [[ -n "$ELECTRON_PID" ]]; then
  RUNNING_CHECKOUT=$(lsof -p "$ELECTRON_PID" 2>/dev/null | rg ".git/worktrees" || echo "")
  if [[ -n "$RUNNING_CHECKOUT" ]]; then
    log "STALE_CODE: Electron running from checkout: ${RUNNING_CHECKOUT}"
  else
    log "STALE_CODE: Electron checkout path OK"
  fi
fi

log "=== HERMES HEALTH CHECK END ==="

# Alert on critical issues
if [[ "$GATEWAY_OK" != "True" ]]; then
  echo "CRITICAL: Hermes gateway unhealthy (port 8642 IPv4)" >&2
  exit 1
fi