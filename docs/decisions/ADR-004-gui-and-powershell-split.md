# ADR-004 – PowerShell for building, Hyper-V Manager for looking

- **Status:** Accepted
- **Date:** 2026-11-12

## Context
Hyper-V can be managed with the GUI (Hyper-V Manager) or PowerShell. The lab has 7 nearly identical VMs that I may need to rebuild.

## Options
| | Hyper-V Manager (GUI) | PowerShell |
|---|---|---|
| Discovering settings | ✅ Everything visible | ❌ Need to know the cmdlet |
| Creating 7 similar VMs | ❌ ~15 clicks each, error-prone | ✅ One command each, identical |
| Rebuild from scratch | ❌ Must remember clicks | ✅ Rerun a `.ps1` file |
| NAT setup | ❌ No GUI exists for `New-NetNat` | ✅ Required |
| Bulk actions | ❌ One by one | ✅ `Get-VM \| Save-VM` |
| Career value | Low | High (infrastructure is automated) |

## Decision
- **Golden image VM → PowerShell** *(changed 2026-11-12 — originally planned with the GUI wizard; I chose PowerShell so the exact commands are recorded and reused for the clone script)*.
- **The 7 lab VMs → PowerShell script** from the golden image.
- **Daily operations → mostly PowerShell**; GUI for a quick visual check.
- **Inside the VMs → SSH from Windows Terminal**; the Hyper-V console only for installation or when SSH is broken.

Learning trick: after doing something in the GUI, inspect it in PowerShell (`Get-VM <name> | Format-List *`) to see how checkboxes map to properties.

## Consequences
- ➕ Understand the concepts visually, and still get a reproducible lab.
- ➖ Need to write and maintain a clone script (stored in [scripts/host/](../../scripts/host/)).
