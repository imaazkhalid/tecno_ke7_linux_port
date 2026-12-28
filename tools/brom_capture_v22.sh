#!/usr/bin/env bash
# Actively poll with mtkclient: catches the MTK preloader/BROM the instant the
# phone enumerates (0e8d:2000 or 0e8d:0003), uploads DA and dumps expdb.
# No volume buttons needed: mtkclient waits for the device, so just reset/plug
# the phone (hold Power ~10 s if hung).
set -u
REPO="$(cd "$(dirname "$0")/.." && pwd)"
PY="$REPO/mtk-venv/bin/python"
MTK="$REPO/mtkclient/mtk.py"
OUT="${OUT:-/tmp/opencode/expdb_v22.bin}"
LOG="${LOG:-/tmp/opencode/brom_capture_v22.log}"
STATUS="${STATUS:-/tmp/opencode/brom_status.txt}"
: > "$LOG"
log() { echo "$(date +%H:%M:%S) $*" | tee -a "$LOG"; }
st() { printf '%s\n' "$*" > "$STATUS"; }

cd "$REPO" || exit 1
log "ACTIVE listener started (mtkclient polling for preloader/BROM; up to ~9 min)"
st "LISTENING active $(date +%H:%M:%S)"

ok=0
for attempt in 1 2 3 4 5 6; do
  rm -f "$OUT"
  log "attempt $attempt: mtkclient waiting for device (max 90s)..."
  timeout 90 "$PY" -u "$MTK" r expdb "$OUT" >> "$LOG" 2>&1
  rc=$?
  if [ -s "$OUT" ] && [ "$(stat -c%s "$OUT")" -ge 20971520 ]; then ok=1; break; fi
  log "attempt $attempt: no capture (rc=$rc), retrying..."
  sleep 1
done
if [ "$ok" != 1 ]; then
  log "FAILED: no successful capture"
  st "FAILED $(date +%H:%M:%S)"
  exit 3
fi

log "CAPTURED: $OUT ($(stat -c%s "$OUT") bytes)"
st "CAPTURED $(date +%H:%M:%S)"
"$PY" - "$OUT" <<'EOF' 2>&1 | tee -a "$LOG"
import re, sys
data = open(sys.argv[1], 'rb').read()
early = [m.group(0).decode('latin1') for m in re.finditer(rb'ke7_wdt: (?:early|panic_timeout|late_initcall)[^\x00\n]*', data)]
hb = [m.group(0).decode('latin1') for m in re.finditer(rb'ke7_wdt: hb \d+[^\x00\n]*', data)]
print(f"ke7_wdt early/late: {len(early)}")
for x in early[:12]: print("  ", x[:220])
print(f"ke7_wdt heartbeats: {len(hb)}")
for x in hb[:80]: print("  ", x[:160])
for kw in (b'Kernel panic', b'panic', b'Unable to handle', b'BUG:', b'Call trace'):
    print(kw.decode(), data.count(kw))
EOF
log "DONE — device should remain in DA/BROM; dump at $OUT"
