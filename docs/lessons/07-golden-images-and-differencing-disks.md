# 07 – Golden images and differencing disks

How to get 7 servers from a single Ubuntu install — and what happens on disk to make it work.
Build steps: [lab/phase-0-foundation.md](../../lab/phase-0-foundation.md) (section 4).

## 1. The idea

A **golden image** is a **master copy** of a system: installed once, updated, configured with everything every server needs, then **frozen**. New machines are made *from* it instead of installing from scratch.

Analogy: a **printing press plate**. You carve the plate carefully once; then you print as many identical pages as you want. Each page can be written on afterwards (that's each server's own config), but the plate itself is never touched.

Without a golden image, 7 VMs = 7 installs × ~15 minutes, 7 chances to click something differently.
With one: 1 install, then 7 clones in about a minute, **all identical**.

## 2. Where it's used in the real world

| Place | Name for the same idea |
|---|---|
| AWS | **AMI** (Amazon Machine Image) — every EC2 server starts from one |
| Azure / GCP | Managed images / machine images |
| VMware | **Templates** |
| Windows deployments | Reference image, prepared with **Sysprep** |
| Docker | **Images** — and they use layers, the same trick as differencing disks |
| Automation | Tools like **Packer** build golden images automatically |

So learning this now = understanding how cloud servers are born.

## 3. Two ways to clone from it

| | **Full copy** | **Differencing disk** (what we use) |
|---|---|---|
| How | Copy the whole `.vhdx` file per VM | Each VM gets a small child disk that points to the parent |
| Disk space | 7 × ~5 GB = ~35 GB | ~5 GB + a little per VM |
| Time to create | Minutes (copying GBs) | Seconds |
| Independence | Each copy stands alone | Children **need** the parent, forever |
| Base can be changed later | Yes | **No** — that would break every child |

## 4. Under the hood: how a differencing disk works

A disk is a long row of **blocks** (chunks of bytes). A differencing (child) `.vhdx` contains:
- a **pointer to its parent** file (path + the parent's unique ID),
- a **table** recording which blocks the child has its own copy of,
- only those blocks.

```
                    PARENT  ubuntu-base.vhdx  (read-only)
  block:   [ 0 ][ 1 ][ 2 ][ 3 ][ 4 ][ 5 ][ 6 ][ 7 ] ...   ← the full Ubuntu install

                    CHILD   app1.vhdx
  block:   [   ][ 1'][   ][   ][ 4'][   ][   ][ 7'] ...   ← only what app1 changed
```

**Reading** block N: does the child have it? → yes: read from the child. No: read from the parent.
**Writing** block N: always written **into the child**. The parent is never modified.

So app1 sees *"parent + its own changes"* as one normal disk. Ubuntu inside the VM has no idea — it just sees a 30 GB drive.

Consequences:
- A fresh child is a few MB; it grows as the VM installs packages, writes logs, stores data (typically 1–3 GB in this lab).
- Windows caches the parent's blocks in RAM once and **shares them** between all running children → reads of common files are fast.
- Small overhead on reads (one extra lookup) — unnoticeable here.

### Why the parent must never change

The child stores *differences* relative to the **exact** bytes of the parent. If the parent changed, the child would see a mix of old and new blocks → a corrupted file system.

Hyper-V protects against this: each child remembers the parent's unique ID. If the parent is modified, its ID changes and Hyper-V **refuses to start the children** ("the chain is broken"). That's why we:
1. delete the base VM (so nobody boots it by accident),
2. mark `ubuntu-base.vhdx` **read-only**.

### You've already met this technology

**Hyper-V checkpoints are differencing disks.** When you take a checkpoint, Hyper-V freezes the current disk and creates an `.avhdx` child; the VM writes there from then on. Restoring = throwing away the child. Docker image layers work on the same "read-only base + writable layer on top" principle.

## 5. Sealing: removing the identity

The golden image will be cloned, so it must contain **no identity**. Otherwise 7 servers would all claim to be the same machine.

| Identity item | Where | Problem if duplicated | How we remove it |
|---|---|---|---|
| Machine ID | `/etc/machine-id` | systemd, logs and DHCP think it's the same machine | `truncate -s 0` → regenerated on first boot |
| SSH host keys | `/etc/ssh/ssh_host_*` | You can't tell servers apart by fingerprint; one stolen key = all servers impersonated | delete → regenerated on first boot |
| cloud-init state | `/var/lib/cloud` | First-boot setup wouldn't run on clones | `cloud-init clean` |
| Hostname | `/etc/hostname` | All called `ubuntu-base` | set per clone (`hostnamectl`) |
| IP address | `/etc/netplan/*.yaml` | Address conflicts | set per clone (fresh clones start at `10.10.0.5`, one at a time) |
| Shell history, logs, apt cache | various | Noise, wasted space | `history -c`, `apt clean` |

Windows has a dedicated tool for this step: **Sysprep**. On Linux, it's these few commands.

## 6. What goes *into* the golden image (and what doesn't)

**In:** things **every** server needs and that rarely change:
- the OS, fully updated
- OpenSSH server
- Hyper-V integration tools (`linux-cloud-tools-virtual`)
- timezone
- your admin user

**Not in:** anything specific to one role — Nginx, MariaDB, PHP, NFS. Those go on each VM afterwards.
Rule: if not *all 7* servers need it, it doesn't belong in the image.

## 7. Updating later

Children are full, normal Ubuntu systems: they **update themselves** with `apt upgrade` like any server (writes go to the child — fine).

If you ever want a newer base (e.g. Ubuntu 26.04): build a **new** golden image (`ubuntu-base-v2.vhdx`). New VMs use v2; existing VMs stay attached to v1. Never edit v1 while children depend on it.

## Key takeaways

- **Golden image** = install once, update, **seal** (remove identity), **freeze**; then clone.
- **Differencing disk** = child stores only changed blocks; reads fall through to the parent; writes always go to the child.
- The parent must **never change** → read-only, base VM deleted.
- Seal = machine ID, SSH host keys, cloud-init state; hostname + IP set per clone.
- Same idea as AWS AMIs, VMware templates, Docker layers — and Hyper-V checkpoints.
