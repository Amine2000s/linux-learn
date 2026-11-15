# Git basics

Git saves **snapshots** (commits) of this folder so any earlier state can be seen or restored.

## The 3 places a change lives

```
 working folder  ──git add──►  staging area  ──git commit──►  history (commits)
 (files you edit)              ("goes in the next snapshot")   (permanent snapshots)
```

`git add` doesn't save anything permanently. It picks **what goes into** the next commit. `git commit` takes the snapshot.

## Everyday commands

```powershell
# What changed since the last commit? (modified, new, deleted files)
git status

# Exact line-by-line changes not yet staged
git diff

# Stage ONE file for the next commit
git add docs/troubleshooting.md

# Stage EVERYTHING: new, modified AND deleted files, in the whole repo
git add -A

# Take the snapshot, with a message saying what and why
git commit -m "Phase 0: clone script waits for a real SSH login"

# List past commits, one line each
git log --oneline
```

## `git add` variants

| Command | New files | Modified files | Deleted files | Where |
|---|---|---|---|---|
| `git add -A` (`--all`) | ✅ | ✅ | ✅ | whole repo |
| `git add .` | ✅ | ✅ | ✅ | current folder and below only |
| `git add -u` (`--update`) | ❌ | ✅ | ✅ | whole repo (only files Git already tracks) |
| `git add <file>` | that file only | | | |

**Safety net:** `.gitignore` lists what `git add -A` must never pick up. Here: ISOs, `.vhdx` disks, SSH keys (`id_ed25519*`).
Check with `git status` before committing.
