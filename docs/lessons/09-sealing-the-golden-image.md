# 09 – Sealing the golden image: every command explained

What each sealing command does, the Linux concepts behind it, and why it's needed.
Concept of golden images: [lesson 07](07-golden-images-and-differencing-disks.md). Steps as run: [lab/phase-0-foundation.md](../../lab/phase-0-foundation.md) (4.4).

## 1. Building blocks

| Symbol / word | Meaning |
|---|---|
| `sudo` | "**s**uper**u**ser **do**": run *this one command* as **root** (the administrator). Needed to change system files in `/etc`. Asks your password, remembers it ~15 min |
| `cmd1 \| cmd2` | **Pipe**: what `cmd1` prints becomes the input of `cmd2` |
| `cmd > file` | **Redirect**: write what `cmd` prints into `file` (replacing its content) |
| `*` | **Wildcard**: "anything". `ssh_host_*` = every file whose name starts with `ssh_host_` |

## 2. What cloud-init is

**cloud-init** runs automatically at boot and sets up a machine **the first time it starts**: hostname, network, users, SSH keys, packages.

It exists because of the cloud: when you create a server on AWS/Azure, the provider passes settings ("call it web01, use this SSH key…") and cloud-init applies them on first boot. That's how one generic image becomes thousands of different servers.

How it knows "first time": it keeps its memory in **`/var/lib/cloud/`**, including an **instance ID**.
- Same ID at boot → "already set up" → does almost nothing.
- New/missing ID → "new machine" → runs first-boot setup.

In this lab there is no cloud provider, but cloud-init is installed and runs at every boot → we make sure it doesn't interfere.

## 3. The commands

### 1 – Stop cloud-init from touching the network
```bash
# Write "network: {config: disabled}" into a cloud-init settings file (as root, via tee)
echo 'network: {config: disabled}' | sudo tee /etc/cloud/cloud.cfg.d/99-disable-network-config.cfg
```
| Piece | Meaning |
|---|---|
| `echo '…'` | Prints the text |
| `\| sudo tee <file>` | `tee` writes its input into the file (and shows it). `sudo` because `/etc/cloud/` is root-only |
| `/etc/cloud/cloud.cfg.d/` | cloud-init's settings folder; every `.cfg` read alphabetically |
| `99-` | Read last → wins over earlier settings |
| `network: {config: disabled}` | YAML: "don't configure the network" |

**Why:** otherwise, at a clone's first boot cloud-init writes `/etc/netplan/50-cloud-init.yaml` with **DHCP**, which would fight with our `50-lab-static.yaml` (and LabSwitch has no DHCP).

> **Trap: why not `sudo echo 'x' > /etc/file`?** The `>` is done by *your* shell (as `server`) **before** sudo runs → "Permission denied". With `echo … | sudo tee file`, the program that writes (`tee`) runs as root.

### 2 – Reset cloud-init's memory
```bash
# Delete cloud-init's state (/var/lib/cloud) and its logs
sudo cloud-init clean --logs
```
Every clone then looks like a **new instance** on first boot. `--logs` also removes `/var/log/cloud-init*.log`.

### 3 – Empty the machine ID
```bash
# Cut /etc/machine-id down to 0 bytes (file stays, content gone)
sudo truncate -s 0 /etc/machine-id
```
| Piece | Meaning |
|---|---|
| `truncate` | Changes a file's **size**; shrinking cuts off the end |
| `-s 0` | **s**ize 0 → empty file |
| `/etc/machine-id` | One random 32-character ID unique to this installation |

Used by systemd, the journal (logs), DHCP clients… 7 clones with the same ID = treated as one machine.
**Empty, not deleted:** at boot, systemd sees an empty file → generates a new random ID. That's the documented reliable way.

### 4a – A small systemd service (safety net for SSH keys)

**systemd** = the first program Linux starts; it starts and supervises everything else. Each managed thing is described by a text file called a **unit**; `.service` units describe programs to run.

```bash
# Write the unit file in one paste (heredoc), as root; hide tee's echo of the content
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
```
| Piece | Meaning |
|---|---|
| `<<'EOF'` … `EOF` | **Heredoc**: everything between the markers is fed as input. Quotes = take text literally (no `$` expansion) |
| `> /dev/null` | `/dev/null` is a special file that **discards** everything written to it — keeps the screen clean |
| `/etc/systemd/system/` | Where **your own** units go (built-in ones: `/usr/lib/systemd/system/`) |

The unit file:
| Line | Meaning |
|---|---|
| `[Unit]` | General info + *when* to run |
| `Description=` | Human-readable label (appears in logs) |
| `Before=ssh.service` | Finish before the SSH server starts. ⚠️ **Not** `ssh.socket`: the socket starts very early (before `basic.target`), while a normal service starts after `basic.target` → "before the socket" creates an **ordering cycle**, and systemd cancels `ssh.socket` to break it (port 22 never opens). Happened in v1 — see [troubleshooting](../troubleshooting.md) |
| `ConditionPathExistsGlob=!/etc/ssh/ssh_host_*_key` | Run **only if no** host key exists (`!` = NOT) → real work only once, on a clone's first boot |
| `[Service]` | *What* to run |
| `Type=oneshot` | Runs once and exits |
| `ExecStart=/usr/bin/ssh-keygen -A` | Create every missing type of host key |
| `[Install]` | How it hooks into boot |
| `WantedBy=multi-user.target` | Start during normal boot ("system ready for users") |

**SSH host keys** = the server's identity card. Your PC remembers its fingerprint after the first "Are you sure you want to continue connecting?". **Without host keys, sshd refuses to start** → you'd be locked out of the clones. cloud-init *may* regenerate them, but on ISO installs it isn't guaranteed → this service guarantees it.

### 4b – Enable the service
```bash
# Make the service start at every boot
sudo systemctl enable regen-ssh-host-keys.service
```
- `systemctl` = command to control systemd.
- `enable` = "start at every boot" → creates a **symlink** (shortcut) in `/etc/systemd/system/multi-user.target.wants/`.
- `start` would mean "run now, once" — not wanted here (keys still existed).

### 4c – Delete the SSH host keys
```bash
# Delete all host key files (private + .pub), no questions asked
sudo rm -f /etc/ssh/ssh_host_*
```
`rm` = remove; `-f` = force (no confirmation, no error if nothing matches); `ssh_host_*` matches every key file (`ssh_host_ed25519_key`, `ssh_host_ed25519_key.pub`, `ssh_host_rsa_key`, …).
**Why:** identical keys on 7 servers = indistinguishable servers, and one stolen key impersonates them all.
The running SSH session survives: host keys are only read when a **new** connection starts.

### 4d – Trust the admin's SSH key (added 2026-11-14)
Run on **Windows** (PowerShell), once the key exists (`ssh-keygen -t ed25519 -C "lab-admin@laptop"`):
```powershell
# Send the PUBLIC key into the VM and append it to server's list of trusted keys
Get-Content "$env:USERPROFILE\.ssh\id_ed25519.pub" | ssh server@10.10.0.5 "mkdir -p ~/.ssh && chmod 700 ~/.ssh && cat >> ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys"
```
- **Key pair:** the *private* key (`id_ed25519`) stays on Windows; the *public* key (`.pub`) can be shown to anyone. A server that lists your public key in `~/.ssh/authorized_keys` lets in whoever proves they hold the private key — no password.
- `chmod 700` / `600`: sshd **ignores** `authorized_keys` if other users could write to it.
- Kept after sealing on purpose: it's the admin's key, not the server's identity (that's the host keys, deleted in 4c).

### 4e – Passwordless sudo
```bash
# Rule: user "server" may run any command as root without typing a password
echo 'server ALL=(ALL) NOPASSWD:ALL' | sudo tee /etc/sudoers.d/90-server-nopasswd
# sudoers files must be read-only (sudo refuses unsafe permissions)
sudo chmod 440 /etc/sudoers.d/90-server-nopasswd
# Check the syntax of all sudoers files — a broken one would break sudo completely
sudo visudo -c
```
Why: the clone script runs `sudo` over SSH without a human. Trade-off recorded in [ADR-007](../decisions/ADR-007-lab-ssh-key-and-passwordless-sudo.md) (revisit in Phase 7).

### 4f – Turn cloud-init off
```bash
# The presence of this empty file tells cloud-init "never run on this machine"
sudo touch /etc/cloud/cloud-init.disabled
```
On our clones cloud-init found no cloud provider and already disabled itself (`cloud-init status` → `disabled-by-generator`), but that's a guess it makes at every boot. The file makes it certain: first boot runs only what we control (machine-id, our SSH key service, netplan).

### 5 – Clean the package cache
```bash
# Delete downloaded .deb files kept by apt
sudo apt clean
```
apt keeps downloaded packages in `/var/cache/apt/archives/` after installing. No use in the base of 7 VMs.
(The `.vhdx` doesn't shrink automatically when files are deleted inside — freed space is reused. Fine here.)

### 6 – Clear shell history
```bash
# Forget the commands typed in this session
history -c
```
Tidiness: clones don't start with the golden image's history.

### 7 – Power off
```bash
# Clean shutdown — NOT reboot
sudo poweroff
```
Rebooting would run exactly the first-boot logic prepared for clones: new machine ID, new SSH keys, new cloud-init instance → sealing undone. **Sealed → off → frozen.**

## 4. Summary

| # | Command | Removes / changes | So that each clone… |
|---|---|---|---|
| 1 | `echo … \| sudo tee …99-disable-network-config.cfg` | cloud-init's network control | …uses only our netplan file |
| 2 | `cloud-init clean --logs` | cloud-init memory + logs | …is a new instance |
| 3 | `truncate -s 0 /etc/machine-id` | machine ID | …gets its own ID |
| 4a–b | `regen-ssh-host-keys.service` + `enable` | adds a safety net | …is guaranteed new SSH keys |
| 4c | `rm -f /etc/ssh/ssh_host_*` | SSH identity | …has its own fingerprint |
| 4d | public key → `authorized_keys` | adds the admin's key | …accepts my key login, no password |
| 4e | `90-server-nopasswd` | adds a sudo rule | …runs sudo from scripts with no prompt |
| 4f | `touch /etc/cloud/cloud-init.disabled` | turns cloud-init off | …has no surprise first-boot actions |
| 5 | `apt clean` | package downloads | …starts from a smaller base |
| 6 | `history -c` | typed commands | …has clean history |
| 7 | `poweroff` | — | …inherits an unbooted, sealed image |

## Key takeaways

- **cloud-init** = first-boot setup tool; it decides "first boot" by its instance ID in `/var/lib/cloud`.
- **`sudo tee`** writes to root-owned files; `sudo echo > file` fails because the redirect isn't run as root.
- **`truncate -s 0`** empties a file without deleting it.
- **systemd units** describe services; `enable` = at every boot, `start` = now.
- **heredoc** (`<<'EOF'`) = paste multi-line content; **`/dev/null`** = the trash can for output.
- Never boot a sealed image — seal, power off, freeze.
