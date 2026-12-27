#!/usr/bin/env bash
# watch-download.sh — resilient downloader for unreliable connections.
#
# Resumes stalled/truncated downloads with HTTP range requests, logs every
# attempt, and NEVER declares success until size + integrity checks pass.
# For .xz files, `xz -t` verifies the embedded CRC64 of the entire stream;
# if an expected SHA-256 is supplied it is checked too. On any mismatch the
# file is deleted and downloaded again from scratch.
#
# Usage: tools/watch-download.sh <url> <dest> <expected-size> [expected-sha256]
#
# Run in background; progress is logged to <dest>.log.
set -u

URL="${1:?usage: watch-download.sh <url> <dest> <expected-size> [sha256]}"
DEST="${2:?}"
EXPECTED_SIZE="${3:?}"
EXPECTED_SHA="${4:-}"
LOG="$DEST.log"
LOCK="$DEST.lock"

# Single-watcher guard
exec 9>"$LOCK"
if ! flock -n 9; then
  echo "$(date -Is) another watcher already running for $DEST" >> "$LOG"
  exit 1
fi

say() { printf '%s %s\n' "$(date -Is)" "$*" | tee -a "$LOG"; }

verify() {
  local actual size
  actual=$(stat -c %s "$DEST" 2>/dev/null || echo 0)
  [ "$actual" = "$EXPECTED_SIZE" ] || { say "size $actual != $EXPECTED_SIZE"; return 1; }
  if [ -n "$EXPECTED_SHA" ]; then
    say "verifying SHA-256..."
    echo "$EXPECTED_SHA  $DEST" | sha256sum -c - || return 1
  fi
  case "$DEST" in
    *.xz)
      say "verifying xz stream (CRC64)..."
      xz -t "$DEST" || { say "xz integrity FAILED"; return 1; }
      ;;
    *.gz)
      say "verifying gzip stream (CRC32)..."
      gzip -t "$DEST" || { say "gzip integrity FAILED"; return 1; }
      ;;
  esac
  say "VERIFIED OK: $DEST ($actual bytes)"
  return 0
}

say "watcher started: $URL -> $DEST (expected $EXPECTED_SIZE bytes)"
ATTEMPT=0
while true; do
  ATTEMPT=$((ATTEMPT+1))
  actual=$(stat -c %s "$DEST" 2>/dev/null || echo 0)
  if [ "$actual" -gt "$EXPECTED_SIZE" ]; then
    say "attempt $ATTEMPT: oversized file ($actual), deleting and restarting"
    rm -f "$DEST"
    continue
  fi
  if [ "$actual" -eq "$EXPECTED_SIZE" ]; then
    if verify; then
      notify-send "KE7 ROM download verified" "$(basename "$DEST")" 2>/dev/null || true
      exit 0
    fi
    say "attempt $ATTEMPT: verification failed, deleting and restarting from scratch"
    rm -f "$DEST"
    continue
  fi
  say "attempt $ATTEMPT: resuming at $actual / $EXPECTED_SIZE bytes"
  # --speed-time/--speed-limit abort a stalled connection; timeout caps a hung process
  timeout 900 curl -L --fail --silent --show-error \
    --continue-at - \
    --speed-time 45 --speed-limit 2000 \
    --connect-timeout 20 --retry 2 --retry-delay 4 \
    -o "$DEST" "$URL" >>"$LOG" 2>&1
  rc=$?
  now=$(stat -c %s "$DEST" 2>/dev/null || echo 0)
  say "attempt $ATTEMPT ended rc=$rc, now $now / $EXPECTED_SIZE bytes"
  sleep 4
done
