# 03 – Hyper-V on a laptop

Running Hyper-V on a laptop (ROG Zephyrus G14) brings extra concerns: battery, sleep, limited RAM, Wi-Fi and heat.

## Health check of my machine (2026-11-03)

| Check | Result | Meaning |
|---|---|---|
| CPU | Ryzen 9 4900HS, 8 cores / 16 threads | ✅ Plenty of vCPUs |
| RAM | 16 GB | ⚠️ The main limit |
| Hypervisor | Running | ✅ Hyper-V active |
| Sleep (S3) + Hibernate | Available | ✅ Still work with Hyper-V |
| Hybrid Sleep | "The hypervisor does not support this standby state" | ℹ️ Normal with Hyper-V, not needed |
| Free disk | ~218 GB | ✅ Enough for the whole lab |
| `Get-VM` | Permission denied | 🔧 Fixed by joining *Hyper-V Administrators* (named "Administrateurs Hyper-V" on this PC — use SID `S-1-5-32-578`) — see [troubleshooting](../troubleshooting.md) |

Commands used:
```powershell
powercfg /a                                    # which sleep states are available
Get-CimInstance Win32_ComputerSystem           # model, RAM, HypervisorPresent
```

## Battery: the hypervisor isn't the problem, running VMs are

With no VMs running, Hyper-V's battery cost is tiny. **Running VMs** drain the battery.

```powershell
# Don't start VMs automatically at boot; save them when Windows shuts down
Set-VM -Name web01 -AutomaticStartAction Nothing -AutomaticStopAction Save

# When done working:
Get-VM | Where-Object State -eq Running | Save-VM   # freeze them (instant resume)
Get-VM | Where-Object State -eq Running | Stop-VM   # clean shutdown
```

- Keep VMs small: 1–2 vCPUs, Dynamic Memory 512 MB–2 GB for Linux servers.
- Heavy lab (4+ VMs running) → plug in the charger.

## Sleep, lid close, hibernate

- **Sleep:** running VMs pause with the host and resume after. Their clocks resync automatically (Integration Services time sync).
- **Hibernate:** works, but writes all RAM — including VM memory — to disk. Slower; a busy VM may occasionally misbehave.
- **Safe habit:** `Save-VM` before closing the lid for a long time or on battery.
- A saved VM keeps a state file on disk roughly the size of its RAM.

## RAM budget (16 GB)

```
Windows + browser + VS Code   ~5–6 GB
Available for VMs             ~9–10 GB  →  the 7 lab VMs at 0.5–1.5 GB each fit
```

## Networking on a laptop

- **Avoid an External switch on Wi-Fi:** bridging over Wi-Fi is unreliable, and VM IPs change whenever you change networks.
- **Use Internal switch + NAT:** VM IPs stay the same everywhere. See [ADR-002](../decisions/ADR-002-internal-switch-with-nat.md).

## Does the virtual switch drain the battery?

**No — not measurably.** With no VMs running:

| Piece | Battery cost when idle | Why |
|---|---|---|
| `LabSwitch` | ~0 | Pure software (`vmswitch.sys`). No hardware behind it, nothing to power. It only does work when a frame passes through — and with no VMs, none do |
| `vEthernet (LabSwitch)` | ~0 | A virtual network card. Windows sends a few tiny discovery packets on it (mDNS/LLMNR); they're just memory copies, no radio involved |
| `LabNAT` | ~0 | It only works when a VM opens a connection. No VMs → empty translation table, no activity |
| Wi-Fi | unchanged | The Internal switch isn't attached to the Wi-Fi card, and has no gateway → Windows' internet route and Wi-Fi power saving are untouched |
| Hyper-V services (`vmms`, `hns`) | already there | They were running before (the Default Switch uses them) |

When VMs run, each packet costs a little CPU — tiny compared to the VMs themselves. **What drains the battery is running VMs, not the network.**

Verify it yourself (admin PowerShell, laptop idle on battery):
```powershell
# Trace the system for 60 seconds and write a report of anything preventing the CPU/devices from idling
powercfg /energy /output "$env:USERPROFILE\Desktop\energy.html" /duration 60
```
Open the report: Hyper-V's virtual adapters should not appear under errors.

## Thermals and gaming (G14)

- Armoury Crate / G-Helper: **Silent** mode on battery for 1–2 idle VMs, **Performance** when plugged in for bigger labs.
- Hyper-V can cost a few % FPS in games and some anti-cheat systems complain. Optional fix: a second boot entry without the hypervisor:
  ```powershell
  bcdedit /copy "{current}" /d "Windows (no Hyper-V)"   # prints a new {GUID}
  bcdedit /set {GUID} hypervisorlaunchtype off
  ```
  Then choose the entry at boot. Only do it if you actually notice problems.

## Battery health over time

```powershell
powercfg /batteryreport /output "$env:USERPROFILE\Desktop\battery.html"
```
Compares design capacity vs current capacity. Make one as a baseline, compare monthly.

## Key takeaways

- Hyper-V idle = negligible battery cost; running VMs = real cost → don't auto-start them, save/stop when done.
- Sleep works; `Save-VM` before long breaks is the safe habit.
- 16 GB RAM → ~10 GB for VMs.
- On Wi-Fi: Internal + NAT, never External.
