# Phase 0 – Foundation

**Goal:** everything needed before building servers: the lab network, a golden Ubuntu image, and a way to clone VMs from it.
**Status:** 🟡 In progress

## Checklist

- [x] Hyper-V enabled, hypervisor running (checked 2026-11-03)
- [x] Laptop health check — sleep, battery, RAM, disk ([lesson 03](../docs/lessons/03-hyper-v-on-a-laptop.md))
- [x] Ubuntu ISO downloaded: `ubuntu-24.04.3-live-server-amd64.iso` (2026-11-12)
- [x] Git repository for this knowledge base (`main` branch, `.gitignore` excludes ISOs/disks/keys)
- [x] Join the *Hyper-V Administrators* group — `Get-VM` works without admin (2026-11-12)
- [x] ISO moved to `C:\ISO` (2026-11-12)
- [x] Create folders `C:\HyperV\Base`, `C:\HyperV\VMs` (2026-11-12)
- [x] Create `LabSwitch` (Internal) + give the host `10.10.0.1` (2026-11-12, after a reboot — see [troubleshooting](../docs/troubleshooting.md))
- [x] Create `LabNAT` — Active, prefix `10.10.0.0/24` (2026-11-12)
- [x] Build the golden image VM `ubuntu-base` (PowerShell) — all settings verified (2026-11-12)
- [x] Install Ubuntu Server + OpenSSH, update it, Hyper-V KVP tools (Windows sees the IP), timezone (2026-11-13)
- [x] Seal (generalize) the golden image, make its disk read-only — `ubuntu-base.vhdx`, 6.63 GB, read-only (2026-11-13)
- [x] First clone by hand: `jump` (10.10.0.10) — works (2026-11-13)
- [x] Write the clone script [scripts/host/new-labvm.ps1](../scripts/host/new-labvm.ps1) (2026-11-13)
- [x] Golden image fixed (2026-11-14): SSH ordering cycle, Windows SSH key + passwordless sudo ([ADR-007](../docs/decisions/ADR-007-lab-ssh-key-and-passwordless-sudo.md)), cloud-init turned off
- [x] `jump` (10.10.0.10) and `backup` (10.10.0.11) recreated with the script, no prompts (2026-11-14)
- [x] Create lb, app1, app2, db, nfs with the script (2026-11-15)
- [x] Confirm the IP plan ([ADR-005](../docs/decisions/ADR-005-ip-addressing-plan.md)) — Accepted 2026-11-15

**Phase 0 done ✅ (2026-11-15)**: all 7 VMs boot with their own hostname, IP, machine-id and host keys, and answer SSH (key) from Windows.

## Steps

### 1. Hyper-V Administrators group (admin PowerShell)
```powershell
Add-LocalGroupMember -SID S-1-5-32-578 -Member $env:USERNAME
```
> On this PC the group is named **"Administrateurs Hyper-V"** (Windows installed in French) → use the SID, not the name. See [troubleshooting](../docs/troubleshooting.md).
Sign out and back in. Check: `Get-VM` works in a normal PowerShell.

### 2. Folders
```powershell
New-Item -ItemType Directory -Force C:\HyperV\Base, C:\HyperV\VMs   # C:\ISO already exists with the ISO
```
| Folder | Holds |
|---|---|
| `C:\ISO` | Installer images |
| `C:\HyperV\Base` | The golden image disk (read-only parent) |
| `C:\HyperV\VMs` | The lab VMs' differencing disks and config |

### 3. Lab network ([ADR-002](../docs/decisions/ADR-002-internal-switch-with-nat.md))
```powershell
New-VMSwitch -Name "LabSwitch" -SwitchType Internal                 # the virtual switch; Windows gets "vEthernet (LabSwitch)"
New-NetIPAddress -IPAddress 10.10.0.1 -PrefixLength 24 `
  -InterfaceAlias "vEthernet (LabSwitch)"                            # Windows = gateway 10.10.0.1
New-NetNat -Name "LabNAT" -InternalIPInterfaceAddressPrefix 10.10.0.0/24   # NAT for the whole subnet
```
Check:
```powershell
Get-VMSwitch LabSwitch
Get-NetIPAddress -InterfaceAlias "vEthernet (LabSwitch)" -AddressFamily IPv4
Get-NetNat
```

> Overlap check (2026-11-12): Wi-Fi is `192.168.100.0/24`, Default Switch `172.26.0.0/20` → no conflict with `10.10.0.0/24`.

### 4. Golden image

**What it is:** one Ubuntu install, fully updated, then "sealed" (its unique identity removed) and frozen as a **read-only parent disk**. Every lab VM is a **differencing disk** on top of it: it only stores its own changes. 7 VMs, one install.

```
            ubuntu-base.vhdx  (read-only, ~5 GB)
         ┌──────┬──────┬───┴───┬──────┬──────┬──────┐
       jump  backup   lb    app1   app2    db    nfs     ← each: small .vhdx holding only its changes
```

> ⚠️ **Never boot or modify the parent once children exist** — every child would break. To update the base later, build a new golden image.

#### 4.1 Create the VM — PowerShell ([ADR-004](../docs/decisions/ADR-004-gui-and-powershell-split.md))

Normal PowerShell (no admin needed — member of Hyper-V Administrators):

```powershell
# Create a Generation 2 VM named ubuntu-base, config stored under C:\HyperV\Base,
# with 2 GB startup RAM, a new 30 GB dynamic disk, plugged into LabSwitch
New-VM -Name "ubuntu-base" -Generation 2 -MemoryStartupBytes 2GB `
  -Path "C:\HyperV\Base" `
  -NewVHDPath "C:\HyperV\Base\ubuntu-base.vhdx" -NewVHDSizeBytes 30GB `
  -SwitchName "LabSwitch"

# Give it 2 virtual CPUs (faster install)
Set-VMProcessor -VMName "ubuntu-base" -Count 2

# Dynamic memory: RAM can shrink to 512 MB when idle and grow up to 2 GB
Set-VMMemory -VMName "ubuntu-base" -DynamicMemoryEnabled $true -MinimumBytes 512MB -MaximumBytes 2GB

# Turn off automatic checkpoints (Windows 11 would create one at every start → extra .avhdx on the golden disk)
Set-VM -Name "ubuntu-base" -AutomaticCheckpointsEnabled $false

# Never start this VM automatically when Windows boots
Set-VM -Name "ubuntu-base" -AutomaticStartAction Nothing

# Let Linux boot under Secure Boot (the default template trusts only Windows)
Set-VMFirmware -VMName "ubuntu-base" -SecureBootTemplate MicrosoftUEFICertificateAuthority

# Insert the Ubuntu ISO into a virtual DVD drive
Add-VMDvdDrive -VMName "ubuntu-base" -Path "C:\ISO\ubuntu-24.04.3-live-server-amd64.iso"

# Boot from that DVD first
Set-VMFirmware -VMName "ubuntu-base" -FirstBootDevice (Get-VMDvdDrive -VMName "ubuntu-base")
```

| Setting | Value | Why |
|---|---|---|
| Generation | **2** | UEFI, Secure Boot, faster; can't change later |
| Memory | **2 GB** startup, dynamic 512 MB–2 GB | The installer wants ~2 GB; clones get less later |
| Network | **LabSwitch** | So the installer can reach the internet through NAT |
| Disk | `ubuntu-base.vhdx`, **30 GB** dynamic | 30 GB is a maximum, not used space. Children inherit this size |
| CPUs | **2** | Faster install/upgrade (1 also works). Not inherited by clones — each lab VM gets its own count |
| Automatic checkpoints | **Off** | Keep the golden disk a single clean file |
| Automatic start | **Nothing** | Battery; never auto-boot the base |
| Secure Boot template | **MicrosoftUEFICertificateAuthority** | Linux won't boot with the Windows-only default |

> `-Path` makes Hyper-V create a subfolder `C:\HyperV\Base\ubuntu-base\` for the VM's config files. The disk goes exactly where `-NewVHDPath` says.

Check:
```powershell
# Generation, memory, CPU count, checkpoint and start settings
Get-VM ubuntu-base | Format-List Name, Generation, MemoryStartup, DynamicMemoryEnabled, ProcessorCount, AutomaticCheckpointsEnabled, AutomaticStartAction

# Secure Boot settings — expect MicrosoftUEFICertificateAuthority
Get-VMFirmware ubuntu-base | Format-List SecureBoot, SecureBootTemplate

# Switch and DVD — expect LabSwitch and the ISO path
Get-VMNetworkAdapter ubuntu-base | Format-List SwitchName
Get-VMDvdDrive ubuntu-base | Format-List Path
```

Start and open the console (the installer needs it — no network/SSH until Ubuntu is installed):
```powershell
# Power on the VM
Start-VM -Name "ubuntu-base"

# Open the VM's screen
vmconnect localhost ubuntu-base
```

#### 4.2 Install Ubuntu Server

In the console window:
- Boot menu → **"Try or Install Ubuntu Server"** → Enter.
- The installer is text-based: **no mouse**. Use `↑ ↓` to move, `Tab` to jump between fields/buttons, `Space` to tick boxes, `Enter` to confirm.

Installer screens:

| Screen | Choice | Why |
|---|---|---|
| Language | English | Error messages match what you'll search online |
| Keyboard | Your real layout (e.g. French AZERTY) | Otherwise your password is typed differently than you think |
| Type of install | **Ubuntu Server** (not minimized) | Keeps `man` pages and common tools |
| Network (`eth0`) | Edit IPv4 → **Manual**: subnet `10.10.0.0/24`, address `10.10.0.5`, gateway `10.10.0.1`, name servers `1.1.1.1,8.8.8.8` | No DHCP on LabSwitch. `.5` = temporary "fresh clone" address, outside the IP plan |
| Proxy | empty | |
| Mirror | default (the test should pass → proves NAT works) | If it fails: network/NAT problem — stop and check |
| Storage | Use an entire disk, ❌ **uncheck "Set up this disk as an LVM group"** | Without LVM the whole 30 GB goes to `/`. (With LVM, Ubuntu only uses part of the disk by default — LVM is a later lesson) |
| Profile | Your name, server name (**I used `golden`**), your username, a password | This user + password exist on **every clone**. The hostname doesn't matter — each clone gets its own |
| Ubuntu Pro | Skip | |
| SSH | ✅ **Install OpenSSH server**, ✅ allow password auth for now, no key import | Keys + hardening come in Phase 2 |
| Featured snaps | none | |

Wait for "Reboot Now". If it asks to remove the installation medium, press Enter.

#### 4.3 First boot — check and update

Log in at the console, then test the network **layer by layer** (the first failure tells you which layer is broken):
```bash
ip a                     # eth0 has 10.10.0.5/24 ?
ping -c 3 10.10.0.1      # reach Windows (the gateway)?        → switch + host IP OK
ping -c 3 1.1.1.1        # reach the internet by IP?            → NAT OK
ping -c 3 ubuntu.com     # reach it by name?                    → DNS OK
```
From Windows, try SSH (nicer than the console — copy/paste works):
```powershell
ssh <your-user>@10.10.0.5
```
Then in the VM:
```bash
sudo apt update && sudo apt full-upgrade -y        # install all updates
sudo apt install -y linux-cloud-tools-virtual      # Hyper-V KVP daemon: lets Windows see the VM's IP (Get-VMNetworkAdapter)
timedatectl list-timezones | grep -i algiers       # find the timezone name
sudo timedatectl set-timezone Africa/Algiers       # cron jobs (backup at 12:00) use this clock
sudo reboot                                        # boot the new kernel once
```

#### 4.4 Seal the image (remove its identity)

Every clone must be a *different* machine. These commands delete what makes this install unique:

```bash
# 1. Stop cloud-init from rewriting network config on clones (we write netplan ourselves)
echo 'network: {config: disabled}' | sudo tee /etc/cloud/cloud.cfg.d/99-disable-network-config.cfg

# 2. Reset cloud-init → on first boot, each clone runs as a "new instance" (regenerates SSH host keys)
sudo cloud-init clean --logs

# 3. Empty the machine ID → systemd generates a new unique one on each clone's first boot
sudo truncate -s 0 /etc/machine-id

# 4a. Safety net: a small systemd service that creates SSH host keys at boot if they're missing
#     (so every clone gets new keys even if cloud-init doesn't do it — without keys, sshd won't start)
sudo tee /etc/systemd/system/regen-ssh-host-keys.service > /dev/null <<'EOF'
[Unit]
Description=Generate missing SSH host keys (first boot of a clone)
Before=ssh.service
ConditionPathExistsGlob=!/etc/ssh/ssh_host_*_key

[Service]
Type=oneshot
ExecStart=/usr/bin/ssh-keygen -A

[Install]
WantedBy=multi-user.target
EOF

# 4b. Enable it so it runs at every boot (it does nothing when keys already exist)
sudo systemctl enable regen-ssh-host-keys.service

# 4c. Delete SSH host keys → each server gets its own fingerprint
sudo rm -f /etc/ssh/ssh_host_*

# 4d. Trust the Windows SSH key — run this line on WINDOWS (PowerShell), not in the VM.
#     Key created once with:  ssh-keygen -t ed25519 -C "lab-admin@laptop"
#     Get-Content "$env:USERPROFILE\.ssh\id_ed25519.pub" | ssh server@10.10.0.5 "mkdir -p ~/.ssh && chmod 700 ~/.ssh && cat >> ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys"

# 4e. Passwordless sudo for "server" (ADR-007), then check the sudoers syntax (a broken file locks sudo)
echo 'server ALL=(ALL) NOPASSWD:ALL' | sudo tee /etc/sudoers.d/90-server-nopasswd
sudo chmod 440 /etc/sudoers.d/90-server-nopasswd
sudo visudo -c

# 4f. Turn cloud-init off completely (nothing for it to do here; our own service handles SSH keys)
sudo touch /etc/cloud/cloud-init.disabled

# 5. Clean up
sudo apt clean                    # drop downloaded package files (smaller disk)
history -c                        # clear shell history
sudo poweroff
```

| What | Why it must be unique |
|---|---|
| `/etc/machine-id` | Identifies the machine to systemd, logs, DHCP. Duplicates cause weird conflicts |
| SSH host keys | Your SSH client recognises a server by them. Identical keys = can't tell servers apart (and a security problem) |
| cloud-init state | Decides "first boot" actions per instance |

`~/.ssh/authorized_keys` is **kept** on purpose: it's *your* key (the admin's), not the server's identity.

#### 4.5 Freeze the disk (Windows, PowerShell)

```powershell
Get-VMSnapshot ubuntu-base                                    # must be empty (no checkpoints)
Remove-VM ubuntu-base -Force                                  # remove the VM config only — the .vhdx stays
Set-ItemProperty C:\HyperV\Base\ubuntu-base.vhdx -Name IsReadOnly -Value $true   # nobody can modify the parent
Get-Item C:\HyperV\Base\ubuntu-base.vhdx | Select-Object Name, Length, IsReadOnly
```
Removing the VM means nobody can accidentally boot the base. The disk is all we need.

### 5. First clone by hand: `jump`

Done by hand once to understand each step; then turned into a script ([scripts/host/](../scripts/host/)).

#### 5.1 Create the VM (Windows PowerShell)
```powershell
# Create a folder for jump's disk
New-Item -ItemType Directory -Force C:\HyperV\VMs\jump

# Create a differencing disk: jump.vhdx stores only jump's changes on top of the read-only golden disk
New-VHD -Path "C:\HyperV\VMs\jump\jump.vhdx" -ParentPath "C:\HyperV\Base\ubuntu-base.vhdx" -Differencing

# Create the VM using that disk, plugged into LabSwitch (config goes under C:\HyperV\VMs\jump)
New-VM -Name "jump" -Generation 2 -MemoryStartupBytes 1GB -Path "C:\HyperV\VMs" `
  -VHDPath "C:\HyperV\VMs\jump\jump.vhdx" -SwitchName "LabSwitch"

# 1 virtual CPU is enough for a jump host
Set-VMProcessor -VMName "jump" -Count 1

# Dynamic memory between 512 MB and 1 GB
Set-VMMemory -VMName "jump" -DynamicMemoryEnabled $true -MinimumBytes 512MB -MaximumBytes 1GB

# No automatic checkpoints, no auto-start at boot, save state when Windows shuts down
Set-VM -Name "jump" -AutomaticCheckpointsEnabled $false -AutomaticStartAction Nothing -AutomaticStopAction Save

# Let Linux boot under Secure Boot
Set-VMFirmware -VMName "jump" -SecureBootTemplate MicrosoftUEFICertificateAuthority

# Power it on (it boots from the disk — no DVD needed)
Start-VM -Name "jump"
```

#### 5.2 Connect to the fresh clone
```powershell
# Wait ~30 s, then check Windows sees it — expect 10.10.0.5 (the golden image's address)
Get-VMNetworkAdapter -VMName "jump" | Select-Object VMName, IPAddresses

# Forget the old fingerprint remembered for 10.10.0.5 (the golden image's, now deleted)
ssh-keygen -R 10.10.0.5

# Connect; answer "yes" to the new fingerprint (the clone's brand-new host key)
ssh server@10.10.0.5
```

#### 5.3 Check the clone got a new identity (inside the VM)
```bash
# A new 32-character ID (not empty)
cat /etc/machine-id

# New host key files exist, created at this boot
ls -l /etc/ssh/ssh_host_*

# Our service ran successfully ("status=0/SUCCESS")
systemctl status regen-ssh-host-keys.service
```

#### 5.4 Give it its own name and IP (inside the VM)
```bash
# Set the hostname to "jump"
sudo hostnamectl set-hostname jump

# Replace the old name in /etc/hosts (line "127.0.1.1 golden") so the machine can resolve its own name
sudo sed -i 's/golden/jump/' /etc/hosts

# Change the IP in the netplan file: 10.10.0.5 → 10.10.0.10
sudo sed -i 's#10.10.0.5/24#10.10.0.10/24#' /etc/netplan/50-lab-static.yaml

# Check both edits
cat /etc/hosts
sudo cat /etc/netplan/50-lab-static.yaml

# Reboot: comes back with the new hostname and the new IP (this SSH session will close)
sudo reboot
```

#### 5.5 Verify (Windows)
```powershell
# Expect 10.10.0.10
Get-VMNetworkAdapter -VMName "jump" | Select-Object VMName, IPAddresses

# Connect to the new address; the prompt should read server@jump
ssh server@10.10.0.10
```

> **Note for cloning:** every fresh clone boots with `10.10.0.5`. Boot **one clone at a time**, SSH in, give it its real hostname + IP, then the next. Because each clone has new SSH host keys, SSH will warn *"REMOTE HOST IDENTIFICATION HAS CHANGED"* for 10.10.0.5 → that's expected: `ssh-keygen -R 10.10.0.5`.

## Log

| Date | What happened |
|---|---|
| 2026-11-03 | Health check: Hyper-V running; `Get-VM` permission denied → [troubleshooting](../docs/troubleshooting.md) |
| 2026-11-07 | Lab design chosen: raw Hyper-V, Internal + NAT, IP plan proposed |
| 2026-11-12 | Ubuntu 24.04.3 ISO downloaded; knowledge base + Git repo created |
| 2026-11-12 | Group join failed (French group name → used SID). `New-VMSwitch` failed with 0x800700B7 → worked after a full reboot. `New-NetNat` failed (wrong parameter name in notes) → fixed. **Lab network up:** LabSwitch (Internal), host 10.10.0.1/24, LabNAT active |
| 2026-11-12 | `ubuntu-base` VM created with PowerShell: Gen 2, 2 vCPU, 2 GB dynamic (512 MB–2 GB), 30 GB disk, LabSwitch, Secure Boot = MicrosoftUEFICertificateAuthority, no auto checkpoints, no auto start. Config version 12.0 |
| 2026-11-12 | Ubuntu installed. Hostname `golden` (VM name in Hyper-V stays `ubuntu-base`), one admin user with a simple lab password — to be replaced by SSH keys in Phase 2 |
| 2026-11-13 | eth0 was DOWN after install (no network config) → fixed with `/etc/netplan/50-lab-static.yaml` (10.10.0.5/24, gw 10.10.0.1). Internet + DNS OK. VM → host ping blocked by Windows Firewall (Public profile) — expected. **SSH from Windows to 10.10.0.5 works** |
| 2026-11-13 | Timezone set to `Africa/Algiers` (CET, +0100); NTP active, clock synchronized |
| 2026-11-13 | First clone `jump` created by hand (section 5): new machine-id + SSH keys, hostname `jump`, IP 10.10.0.10, SSH OK. Steps turned into `scripts/host/new-labvm.ps1` |
| 2026-11-13 | Full upgrade + `linux-cloud-tools-virtual` → Windows sees the VM's IP via KVP. Sealed: cloud-init network disabled + cleaned, machine-id emptied, `regen-ssh-host-keys.service` added, host keys deleted, apt cache cleaned, powered off. VM config removed; **golden disk `C:\HyperV\Base\ubuntu-base.vhdx` = 6.63 GB, read-only** ✅ |
| 2026-11-14 | Script run for `backup` failed: login cut ("Connection closed") at the password prompt → first-boot SSH not really ready yet ([troubleshooting](../docs/troubleshooting.md)). Golden image fixed in temp VM `golden-fix` (`jump` deleted first — it's a child of that disk): Windows key `id_ed25519` in `authorized_keys`, `90-server-nopasswd`, `cloud-init.disabled`; resealed; read-only again (6.66 GB). Script now waits for a **real key login** (`Wait-ForSSH`) and forgets the final IP's old fingerprint too. **`jump` .10 and `backup` .11 recreated with zero prompts**; verified: unique machine-id + host key each, `sudo -n whoami` = root ✅ |
| 2026-11-15 | `lb` .20, `app1` .33, `app2` .34, `db` .50, `nfs` .51 created with the script. Checked from Windows: all 7 VMs answer a key login with the right hostname and a unique machine-id; ~5.7 GB RAM assigned in total. (app1 didn't answer for a minute — it had been paused/saved and resumed: `uptime` showed no reboot.) ADR-005 accepted. Script now also saves each clone's fingerprint under its final IP. **Phase 0 done** ✅ |
