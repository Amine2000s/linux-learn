# 08 – Netplan: giving a Linux server a static IP

How Ubuntu Server configures its network, and what every line of our netplan file means.
Context: the golden VM booted with `eth0 … state DOWN` and no IP → [troubleshooting](../troubleshooting.md).

## 1. Why we needed it

After installation, `eth0` existed (Hyper-V provides the virtual card, MAC `00:15:5d:…`) but **nothing told Ubuntu to use it**. With no instructions, Linux leaves an interface **down**: no IP, no routes → "Network is unreachable".
LabSwitch has **no DHCP server**, so nothing hands out addresses automatically → we write the configuration ourselves.

## 2. The layers: netplan is a translator

```
 /etc/netplan/50-lab-static.yaml      ← YOU write this (simple YAML: "what I want")
            │
            │  sudo netplan apply      (read YAML → translate)
            ▼
 /run/systemd/network/10-netplan-eth0.network   ← generated, never edit
            │
            ▼
 systemd-networkd   (the service that configures interfaces on Ubuntu Server)
            │
            ▼
 Linux kernel: eth0 UP, IP 10.10.0.5, default route → 10.10.0.1
            +
 systemd-resolved: DNS servers 1.1.1.1, 8.8.8.8
```

Linux has several network managers ("**renderers**"): `systemd-networkd` (servers), `NetworkManager` (desktops). Each has its own format. Netplan lets you describe **what you want** once; it generates the right config for the renderer. Generated files in `/run` are rebuilt at every `apply` and every boot.

## 3. The file name: `/etc/netplan/50-lab-static.yaml`

| Part | Meaning |
|---|---|
| `/etc/netplan/` | Where netplan looks. `/etc` = system configuration on Linux |
| `50-` | Files are read in **alphabetical order**; if two configure the same thing, the **later one wins**. The prefix controls order. The installer's file is usually `50-cloud-init.yaml` |
| `lab-static` | Descriptive name |
| `.yaml` | Netplan only reads `.yaml` files |

## 4. The file, line by line

**YAML** = a format where **indentation is structure**: each level is 2 spaces deeper and belongs to the line above. **Tabs are forbidden.**

```yaml
network:                      # everything netplan configures lives under "network"
  version: 2                  # netplan file-format version (2 = current)
  ethernets:                  # TYPE of interfaces below: wired Ethernet cards
    eth0:                     # interface NAME, exactly as "ip a" shows it
      addresses:              # list of IPs for eth0 ("-" = one list item)
        - 10.10.0.5/24        # IP 10.10.0.5 on network 10.10.0.0/24
      routes:                 # list of routes: "to reach X, go via Y"
        - to: default         # default = any destination not on a local network (0.0.0.0/0)
          via: 10.10.0.1      # send it to Windows = the NAT gateway
      nameservers:            # DNS settings
        addresses: [1.1.1.1, 8.8.8.8]   # Cloudflare, then Google
```

| Part | Why it looks like that |
|---|---|
| `ethernets` | Interfaces are grouped by type: `ethernets`, `wifis`, `bridges`, `bonds`, `vlans` |
| `eth0` | Must match the real name. Hyper-V → `eth0`; physical machines often `enp0s3`-style. Check with `ip a` |
| `10.10.0.5/24` | `/24` = first 24 bits (`10.10.0`) are the **network**, the last number is the **host** → every `10.10.0.x` is reachable directly on the switch. `.5` = temporary "fresh clone" address, outside the IP plan |
| `addresses` is a list | An interface can have several IPs |
| `to: default` | Without a default route the VM can only reach 10.10.0.x. Default route = "for everything else, use the gateway" |
| `via: 10.10.0.1` | Windows' `vEthernet (LabSwitch)` address → WinNAT → Wi-Fi → internet |
| `[1.1.1.1, 8.8.8.8]` | A list written on one line (YAML allows both styles). Two DNS servers for redundancy |

> ⚠️ Old guides use `gateway4: 10.10.0.1`. It's **deprecated** (netplan warns on 24.04). Use `routes: - to: default`.

## 5. Permissions: `chmod 600`

```bash
# Owner (root) can read+write; group and others get nothing
sudo chmod 600 /etc/netplan/50-lab-static.yaml
```
- `6` = read (4) + write (2) for the **owner**; `0` for the **group**; `0` for **others**.
- Netplan files can contain **Wi-Fi passwords**, so netplan warns if others can read them.

## 6. Applying

```bash
# Translate the YAML and apply it now
sudo netplan apply

# Safer over SSH: apply, and roll back automatically after 120 s unless you press Enter
sudo netplan try
```
What `apply` does: reads all `/etc/netplan/*.yaml` (syntax errors show the line number) → generates networkd config in `/run/systemd/network/` → networkd brings `eth0` up, sets the IP and route → DNS handed to `systemd-resolved`.
At every boot this is redone from the YAML → **persistent**.

## 7. Checking the result

```bash
# Interface state + IP — expect "state UP", "inet 10.10.0.5/24"
ip a show eth0

# Routing table — expect "default via 10.10.0.1" and "10.10.0.0/24 dev eth0"
ip route

# DNS servers in use for eth0
resolvectl status eth0

# The file netplan generated (curiosity, read-only)
cat /run/systemd/network/10-netplan-eth0.network
```

Reading `ip route`:
| Line | Comes from | Meaning |
|---|---|---|
| `10.10.0.0/24 dev eth0 … src 10.10.0.5` | Automatically, from `/24` | Neighbors 10.10.0.x are directly on eth0 |
| `default via 10.10.0.1 dev eth0` | The `routes:` block | Everything else → Windows |

## 8. Why it stays in the golden image

Every clone boots with this file at `10.10.0.5`. Per clone: SSH in → change `10.10.0.5` to its real IP (e.g. `10.10.0.20` for `lb`) → `sudo netplan apply`. One line per server.

## Key takeaways

- Netplan = YAML "what I want" → translated for `systemd-networkd` → applied to the kernel.
- YAML: indentation = structure, spaces only.
- A static setup needs 3 things: **address** (with prefix), **default route** (gateway), **DNS servers**.
- `ip a` (interface/IP), `ip route` (where packets go), `resolvectl` (DNS) — check in that order.
- `netplan try` when working over SSH.
