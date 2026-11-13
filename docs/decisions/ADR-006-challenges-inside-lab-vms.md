# ADR-006 – Do the book's "local" challenges inside the lab VMs

- **Status:** Accepted
- **Date:** 2026-11-07

## Context
Several book challenges (1, 4.1, 4.3, 9.1) say "deploy locally". My host is Windows, so "locally" would mean WSL or installing tools on Windows.

## Options
| Option | Pros | Cons |
|---|---|---|
| WSL Ubuntu on Windows | Lightweight | Another environment to maintain; not the real target |
| **Inside the lab VMs** | Realistic; reuses the VMs I'm building anyway | Experiments could leave leftovers in VMs used by the final project |

## Decision
Do them **directly in the lab VMs**:

| Challenge | VM |
|---|---|
| Ch 1 – Nginx, 2 sites, HTTPS | `lb` |
| Ch 4 – Node.js app / Python app | `app1` / `app2` |
| Ch 9.1 – WordPress on a single server | `app1` |

Take a **checkpoint before** each challenge and **restore it after**, so the final project starts clean:
```powershell
Checkpoint-VM lb -SnapshotName "clean"
# ... challenge ...
Restore-VMSnapshot -VMName lb -Name "clean" -Confirm:$false
```

## Consequences
- ➕ No WSL; every skill practiced in the real environment.
- ➖ "localhost" becomes the VM's IP: browse `https://10.10.0.20` from Windows. For names like `nodejs-test`, add a line to `C:\Windows\System32\drivers\etc\hosts` (e.g. `10.10.0.33  nodejs-test`).
