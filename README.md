# Linux Learn

My journey from Linux basics to building a production-like infrastructure on my own laptop.

**The goal:** build the final project from *Become A Linux Hero* (Mohamed Eid) — a WordPress platform with a load balancer, two app servers, a database, shared storage, a jump host and a backup server — on **Hyper-V** (Windows 11 Pro), and understand every piece of it.

```
User ──HTTPS──► lb (Nginx) ──► app1 / app2 (WordPress) ──► db (MariaDB)
                                     └──────► nfs (shared /var/www/wordpress)
SysAdmin ──SSH──► jump ──SSH──► every server
                   └── daily backup ──► backup
```

---

## Folder map

| Folder | What's inside | Answers the question… |
|---|---|---|
| [docs/lessons/](docs/lessons/) | Concepts explained for a beginner, numbered in learning order | "How does X work?" |
| [docs/cheatsheets/](docs/cheatsheets/) | Short command references | "What was that command again?" |
| [docs/decisions/](docs/decisions/) | Architecture Decision Records (ADRs) — one decision per file | "Why did we do it this way?" |
| [docs/architecture/](docs/architecture/) | The lab as it is *right now*: diagram, VM inventory, traffic rules | "What does the lab look like?" |
| [docs/troubleshooting.md](docs/troubleshooting.md) | Every problem hit: symptom → cause → fix | "I've seen this error before…" |
| [lab/](lab/) | Build log, one file per phase: exactly what was done, in order | "What did I do, step by step?" |
| [scripts/](scripts/) | Runnable scripts (`host/` = PowerShell on Windows, `vm/` = Bash in VMs) | "How do I rebuild it?" |
| [configs/](configs/) | Copies of important config files, one folder per VM | "What does the config look like?" |

---

## Progress

### Learning
- [x] [01 – Linux command basics](docs/lessons/01-linux-command-basics.md)
- [x] [02 – Hyper-V essentials](docs/lessons/02-hyper-v-essentials.md)
- [x] [03 – Hyper-V on a laptop](docs/lessons/03-hyper-v-on-a-laptop.md)
- [x] [04 – Hyper-V networking under the hood](docs/lessons/04-hyper-v-networking-under-the-hood.md)
- [x] [05 – Virtual switches explained simply](docs/lessons/05-virtual-switches-explained-simply.md)
- [x] [06 – Choosing an Ubuntu image](docs/lessons/06-choosing-an-ubuntu-image.md)
- [x] [07 – Golden images and differencing disks](docs/lessons/07-golden-images-and-differencing-disks.md)
- [x] [08 – Netplan: giving a Linux server a static IP](docs/lessons/08-netplan-static-ip.md)
- [x] [09 – Sealing the golden image: every command explained](docs/lessons/09-sealing-the-golden-image.md)

### Building the lab
Full plan with goals and "done when" for every phase: **[lab/roadmap.md](lab/roadmap.md)**

| Phase | What gets built | Book challenges | Status |
|---|---|---|---|
| [0 – Foundation](lab/phase-0-foundation.md) | LabSwitch + NAT, golden Ubuntu image, VM clones | — | 🟡 In progress |
| 1 – Web basics | Nginx, 2 sites, HTTPS (on `lb`) | Ch 1 | ⬜ |
| 2 – Access | `jump`, SSH keys, SSH hardening, `~/.ssh/config` | Ch 2, 3 | ⬜ |
| 3 – Apps | Node.js (`app1`) and Python (`app2`) behind Nginx | Ch 4 | ⬜ |
| 4 – Data | `db` (MariaDB, dump/restore), `nfs` + mounts | Ch 6, 7 | ⬜ |
| 5 – Web tier | WordPress on `app1`/`app2`, load balancing on `lb` | Ch 8, 9 | ⬜ |
| 6 – Backups | Backup script + cron on `jump` → `backup` | Ch 5 | ⬜ |
| 7 – Lockdown | iptables everywhere, users/groups, logging, final validation | Ch 10 + final | ⬜ |

---

## Conventions

- **Beginner level:** every command gets a short explanation; jargon is defined the first time it appears.
- **File names:** `lowercase-with-dashes.md`. Lessons and ADRs are numbered.
- **Lessons** end with a **Key takeaways** section.
- **ADRs** are never rewritten. If a decision changes, a new ADR *supersedes* the old one. Each has: Context → Options → Decision → Consequences.
- **configs/** mirrors the real path inside the VM: `configs/lb/etc/nginx/nginx.conf` = `/etc/nginx/nginx.conf` on `lb`.
- **Placeholders** look like `<your-user>` — replace the whole thing *including the `< >`*. Never type the brackets: in a shell, `<` and `>` mean redirection.
- **No secrets** in any file (passwords, private keys). Use placeholders like `<DB_PASSWORD>`. `.gitignore` blocks key files and disk images.

## My setup

| | |
|---|---|
| Laptop | ASUS ROG Zephyrus G14 (GA401IV) |
| CPU | AMD Ryzen 9 4900HS — 8 cores / 16 threads, x86-64 |
| RAM | 16 GB |
| Host OS | Windows 11 Pro, Hyper-V enabled |
| Guest OS | Ubuntu Server 24.04.3 LTS (amd64) |
