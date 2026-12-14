# hybrid-cloud-bgp-vpn

![Architecture](docs/architecture.png)


sed -i '1a\
\
![Architecture](docs/architecture.png)' README.md
head -6 README.md

On-prem <-> cloud VPC simulated on one Ubuntu host: dual WireGuard tunnels (primary wg0, backup wg1) + FRR eBGP failover. Docker + Ansible.

```mermaid
flowchart LR
  subgraph A["On-Prem DC - AS 65001 - 10.10.1.0/24"]
    AO["app-onprem<br/>10.10.1.10"] --- GO["gw-onprem<br/>10.10.1.2 / 172.30.0.10"]
  end
  subgraph B["Cloud VPC - AS 65002 - 10.20.1.0/24"]
    GC["gw-cloud<br/>10.20.1.2 / 172.30.0.20"] --- AC["app-cloud<br/>10.20.1.10"]
  end
  GO == "wg0 169.254.10.0/30 - primary - LocPref 200" ==> GC
  GO -. "wg1 169.254.20.0/30 - backup - LocPref 100" .-> GC
```

## Run
```bash
sudo modprobe wireguard
pip install ansible-core && ansible-galaxy collection install community.docker
docker compose up -d --build
docker exec app-onprem ping -c2 10.20.1.10    # should FAIL (isolated)
cd ansible && ansible-playbook setup-vpn-bgp.yml && cd ..
./scripts/verify-network.sh
./scripts/simulate-failover.sh
```

## Results (fill in)
| Metric | Value |
|---|---|
| Failover (wg0 down -> route via wg1) | 6.7s |
| Failback | 1.4s (no loss) |
| Packets lost | 31 of 400 (~6.2s outage) |

## Notes
- `Table = off`: WireGuard installs no routes; FRR owns the kernel routing table.
- Local-pref 200/100 applied inbound on both sides, so both directions prefer wg0.
- `timers bgp 3 9`: 9s worst-case detection of a silent failure.
