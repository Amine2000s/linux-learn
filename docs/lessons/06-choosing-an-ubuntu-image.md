# 06 – Choosing an Ubuntu image

Choosing a Linux image means answering three questions: **which edition, which version, which architecture.**
Decision record: [ADR-003](../decisions/ADR-003-ubuntu-server-24.04-lts.md).

## 1. Edition: Server or Desktop?

| | Desktop | Server |
|---|---|---|
| Interface | Graphical (windows, mouse) | Text only (terminal) |
| Comfortable RAM | ~4 GB | 0.5–1 GB |
| Used for | A personal computer | Real servers, managed over SSH |

7 lab VMs × 4 GB = 28 GB → impossible on 16 GB. With Server, all 7 fit in ~6 GB. And no server in the project needs a screen.
→ **Server.**

## 2. Version: how Ubuntu numbering works

- A new release every 6 months, named **YY.MM**: `24.04` = April 2024.
- Every 2 years, the April release is an **LTS (Long-Term Support)**: 5 years of standard security updates.
- Non-LTS ("interim") releases are supported for only **9 months** → not for servers.

| Version | Type | Supported until | Notes |
|---|---|---|---|
| **24.04** | LTS | 2029 | Matches almost every tutorial and the book. Nginx, PHP 8.3, MariaDB 10.11 |
| 25.10 | Interim | ~mid 2026 (ended) | — |
| 26.04 | LTS | 2031 | Newest. Replaces `sudo` and core tools (`ls`, `cp`…) with Rust rewrites; fewer guides so far |

→ **24.04 LTS**: when stuck, the answers found online match your system.

## 3. Architecture: amd64 or arm64?

Every CPU understands one "language" of machine instructions — its **instruction set architecture (ISA)**. A program built for one ISA is gibberish to another.

| ISA | Also called | Found in |
|---|---|---|
| **x86-64** | **amd64**, x64, Intel 64 | Almost every Windows PC/laptop (Intel *and* AMD), most servers |
| **ARM64** | aarch64 | Phones, Apple M-series Macs, Raspberry Pi, Snapdragon laptops, AWS Graviton |

**Why "amd64" even on Intel?** Around 2000, Intel tried to go 64-bit with a new incompatible design (Itanium) — it flopped. **AMD** instead extended x86 to 64-bit while keeping old programs working and called it **AMD64**. It won; Intel adopted it as "Intel 64". Linux kept the original name. So **amd64 = 64-bit x86, any brand.**

My Ryzen 9 4900HS is x86-64 → **amd64**.

### What if I picked arm64?
**It would not boot.** Hyper-V doesn't translate instructions — the VM's code runs **directly on the real CPU**. The Ryzen can't execute ARM instructions, so it fails immediately (firmware reports nothing bootable).

Tools like **QEMU** *can* run ARM on x86 using **emulation**: they read each ARM instruction in software and translate it into x86 instructions. It works, but it's **10–100× slower**. Hyper-V is fast precisely because it skips translation.

## 4. The file I downloaded

`ubuntu-24.04.3-live-server-amd64.iso` (~3.3 GB) from https://ubuntu.com/download/server
- `24.04.3` = the 3rd **point release** of 24.04 (same version, with updates already included → fewer updates after install).
- `live-server` = the server installer.

## 5. Installer choices

- **"Ubuntu Server"**, not "(minimized)" — minimized removes `man` pages and tools useful for learning.
- ✅ **Install OpenSSH server.**
- Network: the installer will find no connection (LabSwitch has no DHCP) → continue; static IP comes later.
- Skip "featured snaps".

## Key takeaways

- **Server** (RAM), **LTS** (support + matching guides), **amd64** (matches the CPU).
- amd64 = 64-bit x86, on AMD *and* Intel.
- Hyper-V runs code natively → guest architecture **must** match the host CPU. Emulators (QEMU) can cross architectures, but slowly.
