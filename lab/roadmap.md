# Lab roadmap

All phases of the build, from an empty laptop to the full *Become A Linux Hero* infrastructure.
Each phase leaves something **working**; take a checkpoint before each one.

| Phase | Name | VMs involved | Book | Status |
|---|---|---|---|---|
| 0 | Foundation | golden image, then all 7 clones | — | ✅ Done 2026-11-15 |
| 1 | Web basics | lb | Ch 1 | ⬜ |
| 2 | Access | jump + all | Ch 2, 3 | ⬜ |
| 3 | Apps | app1, app2 | Ch 4 | ⬜ |
| 4 | Data | db, nfs, app1, app2 | Ch 6, 7 | ⬜ |
| 5 | Web tier | lb, app1, app2, db, nfs | Ch 8, 9 | ⬜ |
| 6 | Backups | jump, backup | Ch 5 | ⬜ |
| 7 | Lockdown | all | Ch 10 + final | ⬜ |
| 8 | Break & fix | all | — (our addition) | ⬜ |

---

## Phase 0 – Foundation ✅
**Goal:** the lab network, a golden Ubuntu image, and the 7 VMs.
- [x] LabSwitch (Internal) + LabNAT, host = 10.10.0.1
- [x] Golden image `ubuntu-base.vhdx`: installed, updated, sealed, read-only
- [x] First clone by hand (`jump`)
- [x] Clone script `scripts/host/new-labvm.ps1`
- [x] The other 6 VMs (backup, lb, app1, app2, db, nfs)

**Done when:** all 7 VMs boot with their own hostname + IP and answer SSH from Windows.
Log: [phase-0-foundation.md](phase-0-foundation.md)

## Phase 1 – Web basics
**Goal:** first web server, on `lb` (checkpoint → experiment → restore).
- Nginx with a welcome page
- A second site on another port (two Nginx server blocks)
- HTTPS with a self-signed certificate

**Done when:** `https://10.10.0.20` opens from the Windows browser.

## Phase 2 – Access
**Goal:** secure SSH, with `jump` as the only entry point.
- SSH key pair, key-based login
- Hardening: no password login, no root login, port **6546**
- `jump` as a jump host (`ProxyJump`) to reach the other VMs
- `~/.ssh/config` with short names (`ssh app1`, `ssh db`)
- **`jump` gets its own key pair**, trusted by every server, and its own `~/.ssh/config` (the book puts the config on the jump host). Needed anyway: the Phase 6 backup cron runs *on* `jump` and can't use the Windows key

**Done when:** `ssh app1` from Windows goes through `jump`, with keys only, on port 6546 — and from a shell on `jump`, `ssh app1` works with jump's own key.

## Phase 3 – Apps
**Goal:** deploy real applications behind Nginx (checkpoint → experiment → restore).
- Node.js app on `app1`
- Python app on `app2`
- Each behind Nginx as a reverse proxy, running as a service

**Done when:** `https://nodejs-test` and `https://pythonapp-test` open from Windows (via the `hosts` file).

## Phase 4 – Data
**Goal:** the data layer.
- MariaDB on `db`: test data, dump → delete → restore
- WordPress database + dedicated user, access only from `10.10.0.32/29`
- NFS server on `nfs`: export `/var/www/wordpress` to the app block only
- `app1` and `app2` mount the share

**Done when:** a file created on `app1` appears on `app2`, and only the app servers can reach MariaDB.

## Phase 5 – Web tier
**Goal:** WordPress, load balanced.
- WordPress on a single server first (`app1`) — rehearsal
- Nginx + PHP-FPM on `app1` and `app2`, serving WordPress from NFS, using MariaDB on `db`
- DB credentials in a `600` config file
- `lb`: load balancing to both apps, HTTPS, health checks
- Watch the traffic split: `tail -f /var/log/nginx/access.log`

**Done when:** `https://10.10.0.20` shows WordPress, and keeps working with one app server stopped.

## Phase 6 – Backups
**Goal:** automated, daily backups.
- Backup script on `jump`: check disk space → archive remotely → copy to `jump` → push to `backup`
- Date-based file names, a log entry per run, keep only the last 3 days
- `backup`: accepts files only from `jump`, organized by date and server
- cron job: every day at **12:00** (Africa/Algiers)
- Optional (from the book): sync the backup folder to off-site cloud storage (e.g. AWS S3) — skip unless wanted

**Done when:** backups appear on `backup` automatically, and old ones are deleted.

## Phase 7 – Lockdown
**Goal:** production-like security, then prove it.
- Admin and Dev groups; jump user in Admin with sudo
- iptables on every VM, following the [allowed traffic table](../docs/architecture/overview.md#allowed-traffic-target-for-phase-7-firewall-rules)
- SSH only from `jump`; the Windows host reaches only `lb` (80/443) and `jump` (6546)
- Regular updates, centralized logging, SSH access log
- After every firewall change (Challenge 10 test): SSH still works, `apt update` works, `ping 8.8.8.8` works
- Revisit [ADR-007](../docs/decisions/ADR-007-lab-ssh-key-and-passwordless-sudo.md): remove passwordless sudo where it isn't needed

**Done when:** every check in the book's *Security & Validation* list passes:
- [ ] Firewall rules active and correct on each server
- [ ] SSH only through the jump host
- [ ] Website served over HTTPS by the load balancer
- [ ] Both app servers access the NFS share
- [ ] Database reachable only by the app servers
- [ ] Backups stored on the backup server
- [ ] Load balancer keeps serving when one app server goes down

## Phase 8 – Break & fix
**Goal:** troubleshooting practice — break the finished lab on purpose, then find and fix the cause *without knowing it in advance* (take a checkpoint first; ideally someone else — or Claude — picks the fault).
Possible scenarios:
- Disk full on a server (logs, a huge file)
- A service stopped or failing to start (Nginx, PHP-FPM, MariaDB, NFS)
- Wrong ownership / permissions on files or directories
- A broken netplan file, a wrong gateway, broken DNS
- An iptables rule that locks out a service (or yourself)
- NFS share unmounted or the NFS server down while apps are running
- MariaDB refusing connections (bind address, user host, firewall)
- Wrong time / timezone breaking cron or certificates

Each one written up in [troubleshooting.md](../docs/troubleshooting.md) as **symptom → commands used to investigate → root cause → fix**.

**Done when:** every scenario was diagnosed from symptoms alone, and written up.
