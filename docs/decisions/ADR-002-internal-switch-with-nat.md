# ADR-002 – Internal switch with NAT for the lab network

- **Status:** Accepted
- **Date:** 2026-11-07

## Context
The lab VMs need:
1. to reach **each other** (app → db, app → nfs, jump → everyone),
2. to be reachable **from Windows** (browser → lb, terminal → jump),
3. **internet access** (`apt install`, updates),
4. **IPs that never change** (all the firewall/NFS/DB rules depend on them).

The laptop moves between networks (home, office, café) and is on **Wi-Fi**.
Background: [lesson 05](../lessons/05-virtual-switches-explained-simply.md), [lesson 04](../lessons/04-hyper-v-networking-under-the-hood.md).

## Options
| Option | 1. VM↔VM | 2. Windows→VM | 3. Internet | 4. Stable IPs | Notes |
|---|---|---|---|---|---|
| Private switch | ✅ | ❌ | ❌ | ✅ | Fully isolated |
| Internal switch | ✅ | ✅ | ❌ | ✅ | No way out |
| External switch | ✅ | ✅ | ✅ | ❌ | Bridge to real LAN, no NAT; IPs from router change per network; fragile on Wi-Fi |
| Default Switch | ✅ | ✅ | ✅ | ❌ | Built-in NAT + DHCP, but subnet randomized at boot |
| **Internal + WinNAT** | ✅ | ✅ | ✅ | ✅ | 3 commands to set up |

## Decision
One **Internal** switch named `LabSwitch`, subnet **10.10.0.0/24**, Windows at **10.10.0.1** as the gateway, with **WinNAT** (`LabNAT`) for internet access. VMs use **static IPs** (no DHCP on this switch).

```powershell
New-VMSwitch -Name "LabSwitch" -SwitchType Internal
New-NetIPAddress -IPAddress 10.10.0.1 -PrefixLength 24 -InterfaceAlias "vEthernet (LabSwitch)"
New-NetNat -Name "LabNAT" -InternalIPInterfaceAddressPrefix 10.10.0.0/24
```

## Consequences
- ➕ Works identically on any network; VM internet follows the laptop's connection.
- ➕ VMs are hidden from the outside world (NAT is outbound-only) — safer.
- ➖ Every VM needs a static IP configured by hand (netplan).
- ➖ Only one WinNAT per host: extra networks later would need a VM acting as a router.
- ⚠️ If the host joins a VPN, VM traffic usually follows it; some VPNs block this.
- ⚠️ 10.10.0.0/24 must not overlap the home network or a VPN range.
- ⚠️ Windows itself sits on LabSwitch → firewall rules (Phase 7) must limit what the host can reach, too.
