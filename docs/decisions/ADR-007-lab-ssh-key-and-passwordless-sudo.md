# ADR-007 – SSH key and passwordless sudo baked into the golden image

- **Status:** Accepted
- **Date:** 2026-11-14

## Context
The clone script (`scripts/host/new-labvm.ps1`) asked for the VM password twice per clone (SSH login, then sudo). I wanted it to run with no typing.
The lab password is simple and identical on every VM.

## Options
| Option | Pros | Cons |
|---|---|---|
| Keep typing passwords | Nothing to change | 2 prompts × 7 VMs; script can't run unattended |
| Hard-code the password in the script | — | Windows OpenSSH can't take a password from a script (no `sshpass`); password stored in Git history forever |
| **SSH key + passwordless sudo in the golden image** | Zero prompts; the standard way to automate SSH; prepares Phase 2 (key-based login) | Anyone logged in as `server` is root without a password; one private key opens every VM |

## Decision
- Windows key pair `C:\Users\PC\.ssh\id_ed25519` (Ed25519, no passphrase — lab convenience).
- Its public key in the golden image: `/home/server/.ssh/authorized_keys` (dir `700`, file `600`).
- Sudo rule `/etc/sudoers.d/90-server-nopasswd` (`440`): `server ALL=(ALL) NOPASSWD:ALL`, validated with `visudo -c`.
- Added while fixing the golden image (2026-11-14), before resealing. Same session: cloud-init turned off (`/etc/cloud/cloud-init.disabled`).
- The script waits for a real key login (`ssh -o BatchMode=yes … true`) before configuring a clone — `BatchMode` means "never prompt, fail instead", so the script can't hang on a password question.

## Consequences
- ➕ `new-labvm.ps1` runs end to end with no prompts.
- ➕ Password login can be disabled in Phase 2 without losing access.
- ➖ The private key on the laptop has no passphrase → protect the laptop account.
- ➖ Passwordless root for `server` everywhere → **revisit in Phase 7** (keep it only where needed, e.g. the backup user on `jump`).
- `authorized_keys` survives sealing on purpose (it's *my* key); the servers' own identity keys (`ssh_host_*`) are still regenerated per clone.
