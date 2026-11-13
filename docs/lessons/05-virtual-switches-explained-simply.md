# 05 – Virtual switches explained simply

The beginner version of [lesson 04](04-hyper-v-networking-under-the-hood.md), using an analogy instead of jargon.

## Two basic ideas first

**1. A switch is a power strip for network cables.**
Devices plugged into the same switch can talk to each other. That's all it does. A Hyper-V *virtual* switch is the same thing, made of software.

**2. NAT is a receptionist.**
Your home router has **one** address on the internet, but you have many devices. When your phone visits Google, the router sends the request **under its own name**, then passes the reply back to your phone. Google never sees your phone — only the router.
→ **NAT (Network Address Translation) = many private devices sharing one address to reach the internet.**

## The analogy: the laptop is a building, VMs are rooms

```
            🌍 Internet
                │
          📡 Home router (receptionist #1, does NAT)
                │  Wi-Fi
    ┌───────────┴──────────────────────────────┐
    │  🏢 MY LAPTOP (Windows = the building)    │
    │     [VM] [VM] [VM]   ← rooms              │
    └──────────────────────────────────────────┘
```
The only question: **how do we wire the rooms?**

### 🔒 Private — rooms connected only to each other
```
 [VM]──[VM]──[VM]        Windows ✗    Internet ✗
```
No SSH from Windows, no `apt install`. ❌ for our lab.

### 🏠 Internal — rooms + the building owner
```
 [VM]──[VM]──[VM]──Windows        Internet ✗
```
Windows can reach the VMs, but VMs have no internet. ❌ `apt install nginx` fails.

### 🌍 External — each room gets its own door to the street
```
 [VM]  [VM]  [VM]  Windows
   └────┴─────┴──────┴──── 📡 home router
```
Each VM becomes a device on the home network, like a phone or TV; the router gives each an IP. **No NAT on the laptop.**
❌ Changing Wi-Fi (home → office → café) changes every VM's IP and breaks all config. Wi-Fi also handles this mode badly.

### ✅ Internal + NAT — our choice
```
 [VM]──[VM]──[VM]──Windows (10.10.0.1) ──receptionist #2 (NAT)── Wi-Fi ──📡── 🌍
```
Internal switch, and Windows acts as the **receptionist** for the VMs:
- VMs talk to each other ✅
- Windows can SSH into them and open their web pages ✅
- VMs reach the internet through Windows (`apt install` works) ✅
- **VM IPs never change**, whatever Wi-Fi you're on ✅

## The decision in four questions

| Question | Private | Internal | External | **Internal + NAT** |
|---|---|---|---|---|
| VMs talk to each other? | ✅ | ✅ | ✅ | ✅ |
| Windows reaches the VMs? | ❌ | ✅ | ✅ | ✅ |
| VMs reach the internet? | ❌ | ❌ | ✅ | ✅ |
| Same IPs everywhere? | ✅ | ✅ | ❌ | ✅ |

## Why stable IPs matter for this lab

The project is full of rules like:
- "db accepts connections only from 10.10.0.33 and 10.10.0.34"
- "nfs shares the folder only with the app servers"
- "SSH is allowed only from the jump host, 10.10.0.10"

These **only work if IPs never change**.

## What each setup command means

```powershell
New-VMSwitch -Name "LabSwitch" -SwitchType Internal
# → buy the power strip and plug Windows into it

New-NetIPAddress -IPAddress 10.10.0.1 -PrefixLength 24 -InterfaceAlias "vEthernet (LabSwitch)"
# → give Windows an address on that strip: 10.10.0.1 (the "front desk")

New-NetNat -Name "LabNAT" -InternalIPInterfaceAddressPrefix 10.10.0.0/24
# → tell Windows: "be the receptionist for everyone in 10.10.0.x"
```
Inside each VM we then say: *"your address is 10.10.0.X; to reach the internet, go to the front desk at 10.10.0.1"* — that's the **gateway**.

## Common questions, answered

**Q: A VM on a Private switch runs `apt update`. Does it work?**
No. A Private switch has no connection to Windows or to any physical network card, so there is no path out of the VM group at all.

**Q: With an External switch, what happens to `db`'s IP when I move to a café?**
It gets a new IP from the café's router (and loses its home one). Every rule that mentions db's old IP — firewall rules, WordPress config, SSH config — stops working.

**Q: With Internal + NAT, what path does a packet to google.com take?**
1. VM sees google.com is not in 10.10.0.0/24 → sends the packet to its gateway **10.10.0.1** (Windows), through the virtual switch.
2. **WinNAT** on Windows replaces the source `10.10.0.20` with the laptop's Wi-Fi IP (e.g. `192.168.1.50`) and remembers the mapping.
3. The packet leaves through Wi-Fi → home router, which NATs it *again* to your public IP → internet.
4. Google replies → the router translates back → Windows translates back using its mapping → the VM receives it.
(That's two receptionists in a row — "double NAT". Completely normal.)

## Key takeaways

- **Switch** = connects devices. **NAT** = lets private devices share one address to go out.
- **Private** = VMs only. **Internal** = VMs + Windows. **External** = VMs join your real network (no NAT).
- **Internal + NAT** is the only option that gives reach from Windows, internet access, *and* stable IPs.
- The VM's **gateway** is 10.10.0.1 — Windows, acting as the receptionist.
