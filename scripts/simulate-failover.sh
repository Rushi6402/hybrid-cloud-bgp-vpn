#!/usr/bin/env bash
set -uo pipefail
DST=10.20.1.10
LOG=/tmp/failover-ping.log
now() { date +%s.%N; }
route_dev() { docker exec gw-onprem ip route get "$DST" | grep -o 'dev [a-z0-9]*' | awk '{print $2}'; }
wait_dev() {  # $1 = expected dev; prints elapsed seconds
  local t0; t0=$(now)
  for _ in $(seq 1 900); do
    [ "$(route_dev)" = "$1" ] && break
    sleep 0.1
  done
  awk -v a="$t0" -v b="$(now)" 'BEGIN{printf "%.1f", b-a}'
}

echo "baseline path: $(route_dev) (expect wg0)"
docker exec app-onprem ping -c 400 -i 0.2 -q "$DST" > "$LOG" 2>&1 &
PING=$!
sleep 5

echo ">> wg0 down on gw-cloud"
docker exec gw-cloud ip link set wg0 down
echo "failover to wg1 after: $(wait_dev wg1)s"

sleep 10
echo ">> wg0 up on gw-cloud"
docker exec gw-cloud ip link set wg0 up
echo "failback to wg0 after: $(wait_dev wg0)s"

wait "$PING" || true
echo "--- ping summary"
cat "$LOG" | grep -E 'transmitted|rtt'
awk '/transmitted/{lost=$1-$4; printf "lost %d pkts ~ %.1fs outage (0.2s interval)\n", lost, lost*0.2}' "$LOG"
