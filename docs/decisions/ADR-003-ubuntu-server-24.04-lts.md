# ADR-003 – Ubuntu Server 24.04 LTS (amd64) for all VMs

- **Status:** Accepted
- **Date:** 2026-11-12

## Context
All 7 lab VMs run the same OS (cloned from one golden image). I'm a beginner who will rely on online guides when stuck. RAM budget for VMs is ~10 GB. CPU is an AMD Ryzen 9 4900HS (x86-64).
Background: [lesson 06](../lessons/06-choosing-an-ubuntu-image.md).

## Options
| Option | Pros | Cons |
|---|---|---|
| Ubuntu Desktop | Graphical, familiar | ~4 GB RAM each → 7 VMs impossible on 16 GB; servers don't have desktops |
| **Ubuntu Server 24.04 LTS** | Support until 2029; matches most tutorials and the book; well-documented WordPress stack (PHP 8.3, MariaDB 10.11) | Not the newest |
| Ubuntu Server 26.04 LTS | Support until 2031; newest packages | Rust rewrites of `sudo`/coreutils; fewer guides yet — harder to debug as a beginner |
| Interim release (e.g. 25.10) | Newest features | Only 9 months of support |
| arm64 image | — | Won't boot: Hyper-V runs guest code natively on an x86 CPU |

## Decision
**Ubuntu Server 24.04 LTS, amd64** — file `ubuntu-24.04.3-live-server-amd64.iso`.

## Consequences
- ➕ Guides and answers online match my system exactly.
- ➕ Small RAM footprint → the whole lab fits.
- ➖ Everything is done in the terminal / over SSH (which is the point).
- 🔁 Can be revisited later: rebuilding on 26.04 = new golden image + rerun the clone script.
