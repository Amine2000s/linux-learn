# ADR-001 – Raw Hyper-V instead of Multipass

- **Status:** Accepted
- **Date:** 2026-11-07

## Context
The book *Become A Linux Hero* builds every VM with **Multipass** (Canonical's tool for quick Ubuntu VMs). I'm on Windows 11 Pro with Hyper-V enabled.

Key fact: **on Windows, Multipass runs on top of Hyper-V anyway**, and by default it attaches VMs to Hyper-V's **Default Switch**, whose subnet changes at every boot.

The project relies on **fixed IPs everywhere**: firewall rules, NFS exports, database access by CIDR, `~/.ssh/config`, Nginx upstreams.

## Options
| Option | Pros | Cons |
|---|---|---|
| Multipass (as in the book) | One command per VM, cloud-init built in, matches the book | Default Switch → IPs change at reboot; hides how networking works |
| VirtualBox | Familiar, cross-platform | Runs slower next to Hyper-V; a second hypervisor to learn |
| **Raw Hyper-V** | Full control of networking (own switch, NAT, static IPs); teaches real virtualization; already installed | More manual setup: need a golden image and a clone script |

## Decision
Use **raw Hyper-V**, with my own Internal switch + NAT ([ADR-002](ADR-002-internal-switch-with-nat.md)) and a golden-image + differencing-disk approach to create VMs.

## Consequences
- ➕ Stable IPs; I understand and control every layer.
- ➕ Skills transfer to real Hyper-V / datacenter work.
- ➖ Wherever the book says `multipass launch` / `multipass shell`, I translate it to Hyper-V + SSH.
- ➖ I need to build the golden image and a VM-creation script myself (Phase 0).
