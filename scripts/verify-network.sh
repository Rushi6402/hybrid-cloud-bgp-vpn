#!/usr/bin/env bash
set -euo pipefail
est=$(docker exec gw-onprem vtysh -c "show bgp summary" | awk '$1 ~ /^169\.254/ && $10 ~ /^[0-9]+$/' | wc -l)
echo "BGP peers established: $est/2"
docker exec gw-onprem vtysh -c "show ip bgp"
echo "--- kernel BGP routes"
docker exec gw-onprem ip route show proto bgp
echo "--- ping app-onprem -> app-cloud"
docker exec app-onprem ping -c 3 10.20.1.10
echo "--- WAN capture (expect only UDP 51820/51821, no ICMP)"
WAN=$(docker exec gw-onprem sh -c "ip -o -4 addr show | awk '/172.30.0.10/{print \$2}'")
docker exec gw-onprem timeout 6 tcpdump -ni "$WAN" -c 6 'udp port 51820 or icmp' &
sleep 1
docker exec app-onprem ping -c 4 -q 10.20.1.10 >/dev/null
wait || true
