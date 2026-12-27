#!/usr/bin/env bash
# watch-kernel-fetch.sh — resilient full checkout of the partial-clone 4.19 kernel.
#
# downstream-src is a git partial clone (promisor remote); materializing the
# sparse working tree fetches missing blobs, which fails on flaky connections
# with "early EOF"/"invalid index-pack output". This watcher retries until the
# full tree is present, logging every attempt.
set -u

REPO="$(cd "$(dirname "$0")/.." && pwd)"
K="$REPO/downstream-src"
LOG="$REPO/roms/kernel-fetch.log"
LOCK="$REPO/roms/kernel-fetch.lock"
MARKER="arch/arm64/configs/vendor/mt6768_defconfig"

exec 9>"$LOCK"
# Wait for any in-flight fetch to release the lock instead of failing immediately
flock 9

say() { printf '%s %s\n' "$(date -Is)" "$*" | tee -a "$LOG"; }

cd "$K"
# Allow long slow-but-alive transfers so a large promisor pack can complete;
# git only aborts if <1 KB/s for 180 s (or connection drops).
git config http.lowSpeedLimit 1000
git config http.lowSpeedTime 180

ATTEMPT=0
while true; do
  ATTEMPT=$((ATTEMPT+1))
  if [ -f "$MARKER" ] && [ "$(git sparse-checkout list | wc -l)" -eq 0 ]; then
    say "VERIFIED: full kernel tree present ($MARKER)"
    notify-send "KE7 kernel source fetch complete" "downstream-src full tree" 2>/dev/null || true
    exit 0
  fi
  say "attempt $ATTEMPT: expanding kernel tree (sparse-checkout disable)"
  git sparse-checkout disable >>"$LOG" 2>&1
  rc=$?
  say "attempt $ATTEMPT ended rc=$rc"
  sleep 5
done
