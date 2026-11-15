# Architecture overview

> Living document: describes the lab **as it is now**. Last updated: 2026-11-15.

## Diagram

```
 Windows host 10.10.0.1  — browser = "User", terminal = "SysAdmin", gateway + NAT
        │
 ═══════╪══════════════ LabSwitch 10.10.0.0/24 (Internal + NAT) ═════════════════
        │
  ┌─────┴──────┐   HTTP 80   ┌────────────┐  3306   ┌──────────┐   ┌──────────┐
  │ lb  .20    │ ──────────► │ app1 .33   │ ──────► │ db  .50  │   │ nfs .51  │
  │ Nginx LB   │ ──────────► │ app2 .34   │ ──────► │ MariaDB  │   │ /var/www │
  │ HTTPS 443  │             └────────────┘         └──────────┘   └──────────┘
  └────────────┘               app block 10.10.0.32/29    └─ 2049 (NFS) ──┘▲ apps mount it

  ┌────────────┐  SSH :6546 to every VM      ┌────────────┐
  │ jump .10   │ ──────────────────────────► │ backup .11 │ ◄── daily 12:00 backup
  └────────────┘                             └────────────┘
```

## VM inventory

| VM | IP | vCPU | RAM (dynamic) | Disk | Role | Status |
|---|---|---|---|---|---|---|
| ubuntu-base | (10.10.0.5 = fresh-clone address) | — | — | 30 GB max, 6.66 GB used | Golden image: sealed, read-only parent disk, VM config removed; trusts the Windows key, passwordless sudo, cloud-init off | ✅ Built 2026-11-13, fixed 2026-11-14 |
| jump | 10.10.0.10 | 1 | 512 MB–1 GB | diff | SSH entry point, backup cron | ✅ Recreated 2026-11-14 (base only) |
| backup | 10.10.0.11 | 1 | 512 MB–1 GB | diff | Backup storage | ✅ Created 2026-11-14 (base only) |
| lb | 10.10.0.20 | 1 | 512 MB–1 GB | diff | Nginx load balancer + HTTPS | ✅ Created 2026-11-15 (base only) |
| app1 | 10.10.0.33 | 2 | 1–1.5 GB | diff | Nginx + PHP-FPM + WordPress | ✅ Created 2026-11-15 (base only) |
| app2 | 10.10.0.34 | 2 | 1–1.5 GB | diff | Nginx + PHP-FPM + WordPress | ✅ Created 2026-11-15 (base only) |
| db | 10.10.0.50 | 1 | 1–1.5 GB | diff | MariaDB | ✅ Created 2026-11-15 (base only) |
| nfs | 10.10.0.51 | 1 | 512 MB–1 GB | diff | NFS share `/var/www/wordpress` | ✅ Created 2026-11-15 (base only) |

Total: roughly 5–7 GB of RAM when everything runs (measured 2026-11-15, all 7 idle: 5.7 GB). IP choices: [ADR-005](../decisions/ADR-005-ip-addressing-plan.md).

## Allowed traffic (target for Phase 7 firewall rules)

Everything not listed is blocked.

| From | To | Port | Why |
|---|---|---|---|
| Windows host | lb | 80, 443 | The "User" browsing the site |
| Windows host | jump | 6546 | The "SysAdmin" logging in |
| jump | all VMs | 6546 | Administration (SSH only through jump) |
| jump | backup | 6546 | Push backups (scp/rsync over SSH) |
| lb | app1, app2 | 80 | Load-balanced traffic |
| app1, app2 | db | 3306 | WordPress database |
| app1, app2 | nfs | 2049 | Shared WordPress files |
| all VMs | internet (via 10.10.0.1) | 80, 443, 53 | Package updates, DNS |

## Related decisions

- [ADR-001](../decisions/ADR-001-hyper-v-instead-of-multipass.md) – Raw Hyper-V instead of Multipass
- [ADR-002](../decisions/ADR-002-internal-switch-with-nat.md) – Internal switch + NAT
- [ADR-003](../decisions/ADR-003-ubuntu-server-24.04-lts.md) – Ubuntu Server 24.04 LTS
- [ADR-004](../decisions/ADR-004-gui-and-powershell-split.md) – GUI for learning, PowerShell for building
- [ADR-005](../decisions/ADR-005-ip-addressing-plan.md) – IP plan
- [ADR-006](../decisions/ADR-006-challenges-inside-lab-vms.md) – Challenges inside the lab VMs
- [ADR-007](../decisions/ADR-007-lab-ssh-key-and-passwordless-sudo.md) – SSH key + passwordless sudo in the golden image
