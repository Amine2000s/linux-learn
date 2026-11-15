# 02 – Hyper-V essentials

Hyper-V is Microsoft's **hypervisor**: software that lets one physical computer run several **virtual machines (VMs)**, each behaving like a separate computer with its own CPU, RAM, disk and network card. It's included in Windows 11 Pro.

Commands reference: [cheatsheets/hyper-v-powershell.md](../cheatsheets/hyper-v-powershell.md).

## 1. Enabling Hyper-V

Requirement: **CPU virtualization must be on in the BIOS** (AMD-V on AMD, VT-x on Intel).
Check: Task Manager → Performance → CPU → "Virtualization: Enabled".

```powershell
# Admin PowerShell, then reboot
Enable-WindowsOptionalFeature -Online -FeatureName Microsoft-Hyper-V -All
```

Two ways to manage it:
- **Hyper-V Manager** — the graphical tool.
- **PowerShell** — `Get-VM`, `New-VM`, `Start-VM`, … — repeatable and scriptable. See [ADR-004](../decisions/ADR-004-gui-and-powershell-split.md).

## 2. Core concepts

| Concept | What it means |
|---|---|
| **VM** | A virtual computer. Its "hardware" is simulated or shared by the hypervisor |
| **Generation 1 vs 2** | Gen 2 = modern: UEFI firmware, Secure Boot, faster boot. **Always pick Gen 2** unless the OS is very old. Can't be changed after creation |
| **VHDX** | The file that acts as the VM's hard disk. **Dynamic** = grows as data is written (saves space). **Fixed** = full size allocated upfront (slightly faster) |
| **Differencing disk** | A child disk that only stores *changes* on top of a read-only **parent** disk. One "golden image" → many VMs in seconds, using little space |
| **Virtual switch** | The VM's network — see [lesson 04](04-hyper-v-networking-under-the-hood.md) and [lesson 05](05-virtual-switches-explained-simply.md) |
| **Checkpoint** | A snapshot of the VM's state you can roll back to. Great before risky changes. **Not a backup** — it depends on the original disk |
| **Dynamic Memory** | RAM given to the VM grows and shrinks with its needs, between a minimum and a maximum |
| **Integration Services** | Drivers that let guest and host cooperate: clean shutdown, time sync, fast disk/network. Built into modern Linux kernels |
| **Enhanced Session** | Copy/paste, resizable window, drive sharing in the console. Works out of the box for Windows guests; for Linux, use SSH instead |

### Virtual disks (VHD / VHDX) in more detail

**VHD = Virtual Hard Disk**: a **file** on Windows that a VM uses as its hard drive.

```
Windows                                        Inside the VM (Ubuntu)
C:\HyperV\VMs\jump\jump.vhdx   ── appears as ──►  /dev/sda  (a "real" 30 GB disk)
     (just a file)                                 ├── /dev/sda1  boot partition
                                                   └── /dev/sda2  /  (the Linux system)
```

| | VHD (2005) | **VHDX** (2012, what we use) |
|---|---|---|
| Max size | 2 TB | 64 TB |
| Power cut during a write | Can corrupt | Protected by an internal **log** |
| Generation 2 VMs | ❌ | ✅ |

| Type | Behavior | In this lab |
|---|---|---|
| Fixed | File = full size from the start | — |
| Dynamic | Starts small, grows up to the max | Golden image (30 GB max, 6.63 GB used) |
| Differencing | Child storing only changes on a read-only parent ([lesson 07](07-golden-images-and-differencing-disks.md)) | Every lab VM |

```powershell
# Create a differencing disk (New-VHD creates VHD or VHDX — the extension decides)
New-VHD -Path "C:\HyperV\VMs\jump\jump.vhdx" -ParentPath "C:\HyperV\Base\ubuntu-base.vhdx" -Differencing

# Show a disk's type, file size, max size and parent
Get-VHD -Path "C:\HyperV\VMs\jump\jump.vhdx"
```
> ⚠️ Never double-click (mount) `ubuntu-base.vhdx` in Windows — mounting can write to it and break every clone.

## 3. Creating a VM with PowerShell

```powershell
# Create a Gen 2 VM with 2 GB startup RAM, a new 40 GB disk, connected to LabSwitch
New-VM -Name "web01" -Generation 2 -MemoryStartupBytes 2GB `
  -NewVHDPath "C:\HyperV\VMs\web01.vhdx" -NewVHDSizeBytes 40GB -SwitchName "LabSwitch"

Set-VMProcessor web01 -Count 2                     # 2 virtual CPUs
Set-VMMemory web01 -DynamicMemoryEnabled $true -MinimumBytes 1GB -MaximumBytes 4GB
Add-VMDvdDrive web01 -Path "C:\ISO\ubuntu-24.04.3-live-server-amd64.iso"   # insert the "CD"
Set-VMFirmware web01 -FirstBootDevice (Get-VMDvdDrive web01)               # boot from it
Set-VMFirmware web01 -SecureBootTemplate MicrosoftUEFICertificateAuthority # needed for Linux!
Start-VM web01
vmconnect localhost web01                          # open the VM's screen
```

> ⚠️ **Linux + Gen 2 gotcha:** the default Secure Boot template only trusts Windows. Linux VMs need the **MicrosoftUEFICertificateAuthority** template, or they won't boot.

## 4. How virtual CPUs work

A **vCPU** is not a reserved core. It's a thread that the hypervisor schedules onto a real core **only when the VM has work to do**.
- Idle vCPUs cost almost nothing → giving 2 instead of 1 doesn't "use up" your CPU.
- You can give more vCPUs in total than you have threads (e.g. 7 VMs × 2 = 14 on a 16-thread Ryzen) — this is called **overcommitting** and is normal for mostly idle servers.
- More vCPUs only help if the work can run in parallel (compiling, compressing, package installs, many web requests at once).
- The vCPU count is a **VM setting, not stored in the disk** → clones of a golden image don't inherit it; each VM gets its own.

## 5. Planning resources

- **RAM is the real limit.** Leave ~5–6 GB for Windows. A Linux server VM is fine with 0.5–2 GB.
- **Use an SSD** for VHDX files.
- **Golden image trick:** install Ubuntu once, update it, clean its identity, make its disk read-only, then create every lab VM as a differencing disk on top of it.

## 6. Things to know

- VirtualBox/VMware can run alongside Hyper-V, but slower.
- WSL2 and Docker Desktop use Hyper-V technology underneath — they coexist fine.
- **Nested virtualization** (running Docker/Hyper-V *inside* a VM) must be enabled per VM while it's off:
  `Set-VMProcessor web01 -ExposeVirtualizationExtensions $true`
- `Remove-VM` deletes the VM's configuration but **leaves the VHDX file** on disk.

## Key takeaways

- Always Gen 2; for Linux, change the Secure Boot template.
- VHDX = the virtual disk; differencing disks + a golden image = fast, cheap clones.
- Checkpoints are for "undo", not for backups.
- Plan around RAM: 16 GB host → about 10 GB for VMs.
