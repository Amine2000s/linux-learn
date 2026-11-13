# 04 – Hyper-V networking under the hood

How a "network" actually exists inside one laptop. Want the simple version first? Read [lesson 05](05-virtual-switches-explained-simply.md).

## 1. Hyper-V's architecture: partitions

Once Hyper-V is on, Windows itself runs *on top of* the hypervisor. The machine is split into **partitions**:

```
┌──────────────────────────────┐   ┌───────────────────┐   ┌───────────────────┐
│ ROOT (parent) PARTITION      │   │ CHILD PARTITION   │   │ CHILD PARTITION   │
│ = your Windows 11            │   │ = VM "app1"       │   │ = VM "db"         │
│  vmswitch.sys (the switch)   │   │  TCP/IP stack     │   │  TCP/IP stack     │
│  NetVSP (network "server")   │   │  netvsc (driver)  │   │  netvsc (driver)  │
│  physical NIC drivers        │   │                   │   │                   │
└──────────────┬───────────────┘   └─────────┬─────────┘   └─────────┬─────────┘
               │          VMBus (shared-memory channels)             │
               └─────────────────────┴───────────────────────────────┘
┌──────────────────────────────────────────────────────────────────────────────┐
│                               HYPERVISOR                                     │
└──────────────────────────────────────────────────────────────────────────────┘
                              Physical hardware
```

- **The root partition owns the real hardware.** VMs never touch the physical network card directly (except with SR-IOV, a server feature).
- **VMBus** = a fast communication channel between partitions, built on ring buffers in shared memory. No cables: a frame "sent" by a VM is a memory copy.
- **VSP / VSC** (Virtualization Service Provider / Client):
  - In the VM, the **netvsc** driver (Linux: `hv_netvsc`, built into the kernel) is the client.
  - In Windows, **NetVSP** is the provider.
  - The VM believes it has a network card; really it hands Ethernet frames to Windows over VMBus.
- **Two kinds of virtual NIC (network interface card):**
  - **Synthetic** — the VMBus path above. Fast. What we use.
  - **Legacy (emulated)** — pretends to be an old real card. Slow, Gen 1 only.

## 2. What a virtual switch really is

A Hyper-V virtual switch is a **real Layer-2 Ethernet switch implemented in software** (`vmswitch.sys`, in the Windows kernel). It behaves like a physical switch:

- **Ports:** each VM network adapter plugs into a port (and the host, if it has access).
- **MAC table:** learns which MAC address is behind which port and forwards frames there.
- **Broadcasts** (ARP, DHCP discovery) are sent to all ports.
- **VLANs:** understands 802.1Q tags.
- **Extensible:** vendors can plug in filter/forwarding extensions.

So yes — a real Ethernet network exists. The "cables" are VMBus channels; the "switch" is a kernel driver.
Hyper-V VM MAC addresses start with **`00:15:5D`** (Microsoft's prefix).

When Windows itself connects to a switch, it gets a virtual adapter named **`vEthernet (SwitchName)`** — visible in `ipconfig`.

> **Vocabulary**
> - **Layer 2 (L2)** = Ethernet: devices find each other by **MAC address**, through switches.
> - **Layer 3 (L3)** = IP: devices find each other by **IP address**, through routers.
> - **ARP** = "who has IP 10.10.0.50? tell me your MAC".

## 3. The three switch types, technically

### Private
```
 [VM1]──┐
 [VM2]──┼── vSwitch      (no host adapter, no physical uplink)
```
Traffic exists only in memory. Use for isolated segments.

### Internal
```
 [VM1]──┐
 [VM2]──┼── vSwitch ──── vEthernet (Internal)  ← Windows
```
VMs + host share an L2 network. No route outside on its own (Windows doesn't forward between interfaces by default).

### External
```
 [VM1]──┐
 [VM2]──┼── vSwitch ──┬── vEthernet (External) ← host's IP moves HERE
                      └── physical NIC (uplink) ──── home router / LAN
```
When created:
1. The physical NIC is **unbound from TCP/IP** — it becomes a plain uplink port.
2. Windows' IP configuration **moves to `vEthernet (External)`** (network drops for a few seconds).
3. The physical NIC goes **promiscuous** (accepts frames for the VMs' MACs too).
4. Each VM appears on the LAN as a separate machine and gets its IP from the router's DHCP.

## 4. Does an External switch do NAT? **No.**

External = **pure L2 bridging**. No NAT, no routing, no DHCP from Hyper-V. VMs are peers on the real network.

| | External | Internal + NAT |
|---|---|---|
| Layer | L2 bridge | L3 address translation |
| VM IPs come from | Your router's DHCP | You (static) |
| VMs visible on the LAN | Yes | No, hidden behind the host |
| Changing Wi-Fi network | IPs change | Nothing changes |

**The Wi-Fi exception:** 802.11 only lets a client send frames with **its own MAC**. So on Wi-Fi, Hyper-V quietly does **MAC address translation**: it rewrites VM MACs to the laptop's MAC and patches ARP/DHCP packets so replies find the right VM. Still not NAT (VMs still get LAN IPs), but fragile.

## 5. Where NAT comes from: WinNAT and the Default Switch

**WinNAT** = the NAT engine in the Windows kernel, created with `New-NetNat`, sitting on an Internal switch:

```
VM 10.10.0.20 ──► vSwitch ──► vEthernet (LabSwitch) 10.10.0.1
                                     │  WinNAT rewrites the source:
                                     │  10.10.0.20:51000 → 192.168.1.50:62001
                                     ▼
                               Wi-Fi 192.168.1.50 ──► router ──► internet
```
- **Outbound only** by default. To expose a VM: `Add-NetNatStaticMapping` (port forwarding).
- **Only one WinNAT network per host.**

**Default Switch** = an Internal switch managed by the **Host Network Service (HNS)** with NAT + a built-in **DHCP server** + a **DNS proxy** (VMs reachable as `name.mshome.net`). Convenient, but its subnet is **randomized at boot** → useless for fixed IPs. WSL2 and Docker Desktop use the same HNS machinery.

## 6. Per-port features

| Feature | What it does | Command |
|---|---|---|
| VLAN | Tags a VM's traffic with a VLAN ID | `Set-VMNetworkAdapterVlan -VMName app1 -Access -VlanId 10` |
| MAC spoofing | Lets a VM send frames with other MACs (nested VMs, VM routers) | `Set-VMNetworkAdapter app1 -MacAddressSpoofing On` |
| DHCP Guard | Blocks rogue DHCP offers from this VM | `-DhcpGuard On` |
| Router Guard | Blocks router advertisements from this VM | `-RouterGuard On` |
| Port mirroring | Copies traffic to another VM (Wireshark/IDS) | `-PortMirroring Source` / `Destination` |
| Bandwidth limit | Caps throughput (bits/s) | `-MaximumBandwidth 100000000` |

Server-only performance features (need server NICs): **VMQ/vRSS** (spread network load across cores), **SR-IOV** (VM gets a slice of a real NIC, bypassing the switch), **SET** (team several NICs).

## 7. One packet's journey: `app1` pings `db` (same switch)

1. `ping` → Linux TCP/IP builds an ICMP packet, ARPs for db's MAC, wraps it in an Ethernet frame.
2. `hv_netvsc` puts the frame in the **VMBus ring buffer**.
3. **NetVSP** in Windows picks it up → hands it to **vmswitch**.
4. vmswitch looks up the destination MAC → db's port → pushes it into **db's VMBus channel**.
5. db's netvsc receives it as if from a wire; the reply goes back the same way.

It never touches a physical NIC. VM-to-VM speed is often 10+ Gbps, limited only by CPU.

## Try it yourself

```powershell
# Windows (admin or Hyper-V Administrators member)
Get-VMSwitch | Format-Table Name, SwitchType, NetAdapterInterfaceDescription
Get-NetAdapter | Format-Table Name, InterfaceDescription, MacAddress, Status
Get-NetNat
Get-VMNetworkAdapter -All | Format-Table VMName, SwitchName, MacAddress, IPAddresses
```
```bash
# Inside a Linux VM
ip a              # MAC starting with 00:15:5d
lsmod | grep hv   # hv_netvsc, hv_vmbus = the VMBus drivers
ip neigh          # ARP table: MACs this VM has learned
```

## Key takeaways

- Windows becomes the **root partition**; VMs are child partitions talking to it over **VMBus**.
- A virtual switch is a **real L2 switch in software** (`vmswitch.sys`).
- **External = bridge, no NAT.** NAT comes from **WinNAT** (`New-NetNat`) or the Default Switch.
- Only one WinNAT per host; the Default Switch's subnet changes at boot.
