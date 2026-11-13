# Scripts

| Folder | Language | Runs on |
|---|---|---|
| [host/](host/) | PowerShell (`.ps1`) | Windows — creating the network, cloning VMs, bulk operations |
| [vm/](vm/) | Bash (`.sh`) | Inside the Linux VMs — backup script, setup helpers |

## Rules

- Every script starts with a comment header: **what it does, where it runs, how to run it, example.**
- No secrets inside scripts — read them from a protected file or prompt for them.
- A script must be safe to run twice (check before creating things).

*(Empty for now — the first script will be the VM clone script in Phase 0.)*
