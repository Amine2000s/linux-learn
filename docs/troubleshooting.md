# Troubleshooting log

Every problem hit during the lab: **symptom → cause → fix**. Newest at the top.

---

## `-bash: syntax error near unexpected token 'newline'` (typing `<placeholder>` literally)

- **Date:** 2026-11-13
- **Where:** `golden` VM, setting the timezone
- **Symptom:**
  ```
  server@golden:~$ sudo timedatactl set-timezone <Africa/Algiers>
  -bash: syntax error near unexpected token `newline'
  ```
- **Cause (two mistakes):**
  1. `<Region/City>` in the docs is a **placeholder** — replace it *including the brackets*. In bash, `<` and `>` are **redirection operators**: `<file` = read input from a file, `>file` = write output to a file. The final `>` had no file name after it → syntax error.
  2. Typo: `timedatactl` instead of **`timedatectl`**.
- **Fix:**
  ```bash
  # Set the timezone (no brackets)
  sudo timedatectl set-timezone Africa/Algiers
  ```
- **Lesson:** in docs, `<something>` = "put your value here". In bash, `<` `>` `|` `&` `;` are special characters. Use **Tab** to auto-complete command names → typos show up immediately.

---

## VM can ping the internet but not the Windows host (`ping 10.10.0.1` fails)

- **Date:** 2026-11-13
- **Where:** `golden` VM → Windows host
- **Symptom:** `ping 1.1.1.1` and `ping ubuntu.com` work, but `ping 10.10.0.1` gets no reply.
- **Why that's a clue:** internet traffic *goes through* 10.10.0.1 (it's the gateway), so the switch, ARP and routing to Windows all work. Only packets addressed **to Windows itself** are dropped.
- **Cause:** **Windows Defender Firewall**. The new `vEthernet (LabSwitch)` adapter is an "unidentified network" → **Public** profile → inbound ping (ICMP echo request) is blocked by default. Traffic that Windows merely *forwards/NATs* isn't inbound to the host, so it isn't affected.
- **Check (PowerShell):**
  ```powershell
  # Which firewall profile the lab adapter uses — expect Public
  Get-NetConnectionProfile -InterfaceAlias "vEthernet (LabSwitch)"
  ```
  Result (2026-11-13): `Name: Unidentified network`, `NetworkCategory: Public`, `IPv4Connectivity: LocalNetwork` → cause confirmed.
- **Fix (admin PowerShell)** — allow ping only from the lab subnet, nothing else:
  ```powershell
  # Allow inbound ICMPv4 echo requests (type 8 = ping) coming from 10.10.0.0/24 only
  New-NetFirewallRule -DisplayName "Lab - Allow ping from 10.10.0.0/24" `
    -Direction Inbound -Protocol ICMPv4 -IcmpType 8 -RemoteAddress 10.10.0.0/24 -Action Allow
  ```
- **Status:** 🟡 to apply (optional — the lab works without it; it's for diagnostics)
- **Lesson:** "no reply" ≠ "no connection". A firewall silently dropping packets looks exactly like a dead host. If the path *through* a machine works but the machine itself doesn't answer, suspect its firewall.

---

## Golden VM after install: `eth0 … state DOWN`, no IP, "Network is unreachable"

- **Date:** 2026-11-12
- **Where:** `golden` VM (ubuntu-base), first login after installing Ubuntu
- **Symptom:**
  ```
  2: eth0: <BROADCAST,MULTICAST> mtu 1500 qdisc noop state DOWN
      link/ether 00:15:5d:64:78:03
  ping: connect: Network is unreachable
  ping: ubuntu.com: Temporary failure in name resolution
  ```
- **How to read it:**
  - `00:15:5d` MAC → the Hyper-V virtual NIC exists (hardware side OK).
  - `state DOWN`, no `UP` flag, no `inet` line → interface off, no IP.
  - "Network is unreachable" → the kernel has **no route**; the packet is never sent (≠ a timeout, which means sent but no reply).
  - DNS failure is a consequence: no network → can't reach a DNS server.
- **Cause:** Ubuntu had **no network configuration for eth0** — most likely the installer's network screen was passed without saving the manual IPv4 settings (LabSwitch has no DHCP, so nothing configures it automatically).
- **Fix:** write a netplan file and apply it:
  ```bash
  # Create the config file
  sudo nano /etc/netplan/50-lab-static.yaml
  ```
  ```yaml
  network:
    version: 2
    ethernets:
      eth0:
        addresses:
          - 10.10.0.5/24
        routes:
          - to: default
            via: 10.10.0.1
        nameservers:
          addresses: [1.1.1.1, 8.8.8.8]
  ```
  ```bash
  # Only root may read it
  sudo chmod 600 /etc/netplan/50-lab-static.yaml
  # Apply it
  sudo netplan apply
  ```
- **Status:** ✅ Fixed 2026-11-13 — internet by IP and by name works (`ping 1.1.1.1`, `ping ubuntu.com`).
- **Lesson:** debug networks **bottom-up**: interface UP? → IP present? → gateway reachable? → internet by IP? → DNS? The first failing layer is the problem.

---

## `New-NetNat`: "A parameter cannot be found that matches parameter name 'InternalIPInterfacePrefix'"

- **Date:** 2026-11-12
- **Where:** Windows, admin PowerShell
- **Symptom:** `New-NetNat -Name "LabNAT" -InternalIPInterfacePrefix 10.10.0.0/24` → `NamedParameterNotFound`.
- **Cause:** wrong parameter name in my notes (missing the word *Address*). The command exists; that parameter doesn't.
- **Fix:**
  ```powershell
  New-NetNat -Name "LabNAT" -InternalIPInterfaceAddressPrefix 10.10.0.0/24
  ```
- **Lesson:** `NamedParameterNotFound` = typo in a `-Parameter`. Check the real names with `Get-Help <Command> -Parameter *`, or type the start of the parameter and press **Tab** to auto-complete it.

---

## `New-VMSwitch`: "Internal miniport create failed … Cannot create a file when that file already exists (0x800700B7)"

- **Date:** 2026-11-12
- **Where:** Windows, admin PowerShell — `New-VMSwitch -Name "LabSwitch" -SwitchType Internal`
- **Symptom:**
  ```
  New-VMSwitch : Failed while adding virtual Ethernet switch connections.
  Internal miniport create failed, name = '2E2D315A-…', friendly name = 'LabSwitch', MAC = 'DYNAMIC':
  Cannot create a file when that file already exists. (0x800700B7).
  ```
- **What it means:** an Internal switch has two parts: the switch itself, and a virtual network card for Windows (the **internal miniport** = the future `vEthernet (LabSwitch)` adapter). Creating that adapter failed because Windows thinks an object with that identity **already exists** — typically a leftover from an earlier (partly failed) attempt, or stale network configuration.
- **Checked (non-admin, 2026-11-12):** no hidden/ghost `vEthernet (LabSwitch)` adapter, no VPN adapters, no pending reboot; services `vmms`, `hns`, `vmcompute` running.
- **Checked (admin):** `Get-VMSwitch` / `Get-VMNetworkAdapter -ManagementOS` showed no leftover `LabSwitch` — only the Default Switch.
- **Fix:** ✅ a **full reboot** (not just sign-out), then the same command worked:
  ```powershell
  # Recreate the Internal switch after restarting Windows
  New-VMSwitch -Name "LabSwitch" -SwitchType Internal
  ```
- **Lesson:** Hyper-V keeps network state in memory (services `vmms`, `hns`). When a create fails with "already exists" but nothing is visible, a reboot clears that stale state. Try it before anything destructive (like resetting the network stack with `netcfg -d`).

---

## `Add-LocalGroupMember -Group "Hyper-V Administrators"` fails

- **Date:** 2026-11-12
- **Where:** Windows PowerShell
- **Symptom:** the command to join the Hyper-V Administrators group doesn't work.
- **Cause:** Windows was **installed in French**. Built-in group names keep the install language even if the display language is English → the group is really called **"Administrateurs Hyper-V"** (and the admin account "Administrateur"). A group named "Hyper-V Administrators" doesn't exist on this PC.
  Found with: `Get-LocalGroup -SID S-1-5-32-578`
- **Fix:** refer to the group by its **SID** (Security Identifier), which is identical on every Windows in every language. Admin PowerShell:
  ```powershell
  Add-LocalGroupMember -SID S-1-5-32-578 -Member $env:USERNAME
  ```
  Then sign out and back in.
- **Lesson:** names are labels for humans; IDs are what the system really uses. Scripts should use SIDs for built-in groups. Linux has the same idea: users/groups are really numbers (UID/GID — `root` is 0), names are labels (`id`, `ls -n`).

---

## `Get-VM`: "You do not have the required permission to complete this task"

- **Date:** 2026-11-03
- **Where:** Windows PowerShell (non-admin)
- **Symptom:** `Get-VM` and `Get-VMSwitch` fail with a permission error, even though Hyper-V is enabled.
- **Cause:** managing Hyper-V requires either an elevated (admin) PowerShell, or membership in the local **Hyper-V Administrators** group. My normal account had neither.
- **Fix:** once, in an admin PowerShell:
  ```powershell
  Add-LocalGroupMember -SID S-1-5-32-578 -Member $env:USERNAME   # SID, not name — see entry above
  ```
  Then **sign out and back in** (group membership is only read at login).
- **Status:** ✅ Fixed 2026-11-12 (joined via SID, then reboot) — `Get-VM` now works in a normal PowerShell.
- **Lesson:** group membership changes need a new login session to take effect — same rule on Linux (`usermod -aG` → log out/in).

---

## Template

```markdown
## <short error message or symptom>

- **Date:**
- **Where:** (host / which VM / which command)
- **Symptom:** what I saw (paste the exact error)
- **Cause:** why it happened
- **Fix:** what solved it (commands)
- **Lesson:** what to remember
```
