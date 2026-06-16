#!/usr/bin/env bash
# Record an integration_test run on the emulator to a single mp4.
# Handles clips longer than screenrecord's 180s cap by recording 175s
# segments while the test runs, then concatenating them with ffmpeg.
#
# Usage: record_clip.sh <test_file> <out_mp4> [extra dart-define args...]
set -u
export MSYS_NO_PATHCONV=1   # stop Git Bash mangling /sdcard/... paths
export PATH="$PATH:/c/Users/moham/AppData/Local/Android/Sdk/platform-tools"
FFMPEG="/c/Users/moham/Downloads/ffmpeg-2025-11-06-git-222127418b-essentials_build/bin/ffmpeg.exe"

TEST="$1"; OUT="$2"; shift 2; EXTRA=("$@")
DEV=emulator-5554
PROJ="$(cd "$(dirname "$0")/.." && pwd)"

echo ">> clean device segments"
adb -s "$DEV" shell rm -f '/sdcard/seg_*.mp4' /sdcard/.recflag
adb -s "$DEV" shell touch /sdcard/.recflag

echo ">> start segment recorder (device loop)"
adb -s "$DEV" shell 'i=0; while [ -f /sdcard/.recflag ]; do screenrecord --time-limit 175 --bit-rate 8000000 /sdcard/seg_$i.mp4; i=$((i+1)); done' &
RECPID=$!

echo ">> run test: $TEST"
( cd "$PROJ" && flutter test "$TEST" -d "$DEV" "${EXTRA[@]}" ) 2>&1 | tail -50
RC=${PIPESTATUS[0]}

echo ">> stop recorder (rc=$RC)"
adb -s "$DEV" shell rm -f /sdcard/.recflag
adb -s "$DEV" shell pkill -INT screenrecord 2>/dev/null
sleep 5
kill "$RECPID" 2>/dev/null

echo ">> pull segments"
TMP=/c/tmp/recsegs; rm -rf "$TMP"; mkdir -p "$TMP"
segs=$(adb -s "$DEV" shell ls /sdcard/seg_*.mp4 2>/dev/null | tr -d '\r')
for f in $segs; do adb -s "$DEV" pull "$f" "$TMP/" >/dev/null 2>&1; done

echo ">> concat -> $OUT"
list="$TMP/list.txt"; : > "$list"
for f in $(ls "$TMP"/seg_*.mp4 2>/dev/null | sort -V); do echo "file '$f'" >> "$list"; done
if [ -s "$list" ]; then
  "$FFMPEG" -y -f concat -safe 0 -i "$list" -c copy "$OUT" 2>/dev/null \
    || "$FFMPEG" -y -f concat -safe 0 -i "$list" -c:v libx264 -preset veryfast "$OUT" 2>/dev/null
  echo "RESULT rc=$RC out=$OUT size=$(stat -c%s "$OUT" 2>/dev/null || echo 0)"
else
  echo "RESULT rc=$RC NO_SEGMENTS"
fi