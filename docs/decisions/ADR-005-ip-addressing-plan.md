# ADR-005 – IP addressing plan

- **Status:** Accepted (2026-11-15 — all 7 VMs built with this plan)
- **Date:** 2026-11-07

## Context
Network: `10.10.0.0/24` on LabSwitch, gateway `10.10.0.1` ([ADR-002](ADR-002-internal-switch-with-nat.md)).
The project requires the database to accept connections **only from the app servers network, using CIDR** — so the app servers should sit in their own small address block.

> **CIDR in one line:** `10.10.0.32/29` means "the first 29 bits are fixed" → a block of 2^(32−29) = **8 addresses**: 10.10.0.32 → 10.10.0.39.

## Decision
| VM | IP | Role |
|---|---|---|
| (Windows host) | 10.10.0.1 | Gateway / NAT, "User" browser and "SysAdmin" terminal |
| jump | 10.10.0.10 | Only SSH entry point; runs the backup cron |
| backup | 10.10.0.11 | Receives backups from jump only |
| lb | 10.10.0.20 | Nginx load balancer, HTTPS |
| app1 | 10.10.0.33 | Nginx + PHP-FPM + WordPress |
| app2 | 10.10.0.34 | Nginx + PHP-FPM + WordPress |
| db | 10.10.0.50 | MariaDB |
| nfs | 10.10.0.51 | NFS server for `/var/www/wordpress` |

- **App servers block:** `10.10.0.32/29` (room for up to 6 app servers: .33–.38).
- **DNS for VMs:** `1.1.1.1`, `8.8.8.8`.
- **SSH port:** `6546` on every VM (from the book).
- Gaps between groups leave room to grow without renumbering.

## Clarification: an address *block*, not a separate *subnet*

All VMs are on **one subnet, `10.10.0.0/24`** (one switch, every netplan uses `/24`). app1 talks to db directly, no router.
`10.10.0.32/29` is only a **range reserved for app servers**, so that rules can say "the app servers" with one CIDR:

```bash
# iptables on db: MySQL only from the app block
iptables -A INPUT -p tcp --dport 3306 -s 10.10.0.32/29 -j ACCEPT
```
```
# /etc/exports on nfs: share only with the app block
/var/www/wordpress  10.10.0.32/29(rw,sync,no_subtree_check)
```
(MariaDB writes the same block as `10.10.0.32/255.255.255.248`.)

| | Real separate subnet | Our address block |
|---|---|---|
| VM config | Different network (e.g. `10.10.1.0/24`) | Everyone `10.10.0.0/24` |
| app → db | Through a **router** | Direct on the switch |
| Isolation from | Network design | **Firewall rules** on each server |

A real separate subnet would need a second switch + a router VM (only one WinNAT per host) — possible later as an advanced exercise; not required by the book.

## Consequences
- ➕ DB/NFS rules can use one CIDR (`10.10.0.32/29`) instead of listing every app server.
- ➕ Adding `app3` = `10.10.0.35`, no rule changes.
- ➖ All IPs are static: configured by hand in each VM's netplan file.
