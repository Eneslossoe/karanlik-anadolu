#!/usr/bin/env bash
# 4-player co-op test: 1 headless host + 3 headless clients on localhost (ENet).
# Usage: GODOT=/path/to/godot tools/test_multiplayer.sh
set -u
GODOT=${GODOT:-godot}
cd "$(dirname "$0")/.."
LOG=${LOG_DIR:-/tmp/ka_mp}; mkdir -p "$LOG"
"$GODOT" --headless --path . -- --mp-host 3 --test-kit --no-hud > "$LOG/host.log" 2>&1 &
HOST=$!
sleep 4
for i in 1 2 3; do
  "$GODOT" --headless --path . -- --mp-client --no-hud > "$LOG/client$i.log" 2>&1 &
  eval "C$i=\$!"
  sleep 1
done
wait $HOST; H=$?
wait $C1; R1=$?; wait $C2; R2=$?; wait $C3; R3=$?
grep -h "\[TEST\]" "$LOG/host.log" "$LOG"/client*.log
echo "exit codes: host=$H clients=$R1,$R2,$R3"
[ $H -eq 0 ] && [ $R1 -eq 0 ] && [ $R2 -eq 0 ] && [ $R3 -eq 0 ] && echo "MULTIPLAYER TEST PASS" || { echo "MULTIPLAYER TEST FAIL"; exit 1; }
