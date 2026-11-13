# 01 – Linux command basics

A refresher on the commands you use every day in a Linux terminal.
Quick reference version: [cheatsheets/linux-basics.md](../cheatsheets/linux-basics.md).

## Where am I? Moving around

The file system is a tree that starts at `/` (called "root"). Your personal folder is your **home**, written `~` (for example `/home/amine`).

| Command | What it does |
|---|---|
| `pwd` | **P**rint **w**orking **d**irectory — shows where you are |
| `ls` | **L**i**s**t files in the current folder |
| `ls -la` | List **a**ll files (including hidden ones starting with `.`) in **l**ong format (permissions, owner, size, date) |
| `cd folder` | **C**hange **d**irectory — go into `folder` |
| `cd ..` | Go up one level (`..` always means "the parent folder") |
| `cd ~` or just `cd` | Go to your home folder |
| `cd -` | Go back to the previous folder you were in |

**Absolute vs relative paths**
- Absolute: starts with `/` → `/etc/nginx/nginx.conf` works from anywhere.
- Relative: starts from where you are → `nginx/nginx.conf` only works if you're in `/etc`.

## Creating things

| Command | What it does |
|---|---|
| `touch file.txt` | Creates an empty file (or updates the date of an existing one) |
| `mkdir folder` | Creates a folder |
| `mkdir -p a/b/c` | Creates nested folders in one go (`-p` = create **p**arents as needed, no error if they exist) |

## Copying, moving, deleting

| Command | What it does |
|---|---|
| `cp a.txt b.txt` | Copies `a.txt` to `b.txt` |
| `cp -r dir1 dir2` | Copies a folder and everything inside (`-r` = **r**ecursive) |
| `mv a.txt b.txt` | Renames a file (moving within the same folder = renaming) |
| `mv a.txt folder/` | Moves a file into a folder |
| `rm file.txt` | Deletes a file — **there is no recycle bin** |
| `rm -r folder` | Deletes a folder and everything inside — be careful |
| `rmdir folder` | Deletes a folder only if it's empty (a safe option) |

> ⚠️ `rm -rf` deletes without asking and without undo. Always double-check the path before pressing Enter.

## Looking inside files

| Command | What it does |
|---|---|
| `cat file.txt` | Prints the whole file to the screen |
| `less file.txt` | Opens a scrollable viewer (arrows / PageUp / PageDown, `/word` to search, `q` to quit) |
| `head file.txt` | First 10 lines (`head -n 20` for 20) |
| `tail file.txt` | Last 10 lines. `tail -f` keeps following the file as it grows — essential for logs |
| `nano file.txt` | Simple text editor: `Ctrl+O` save, `Ctrl+X` exit |

## Getting help

- `man ls` — the full **man**ual page for any command (`q` to quit, `/word` to search).
- `ls --help` — a shorter summary.

## Shortcuts that save time

| Key | Effect |
|---|---|
| `Tab` | Auto-completes file and command names — press twice to see options. Use it constantly |
| `↑` / `↓` | Scroll through previous commands |
| `Ctrl+C` | Stop the running command |
| `Ctrl+L` | Clear the screen (same as `clear`) |
| `Ctrl+R` | Search your command history by typing part of a command |
| `history` | List your past commands |

## Key takeaways

- `/` is the root of everything; `~` is your home; `..` is the parent folder.
- `-r` (recursive) is needed to copy or delete folders.
- Deleting is permanent — there is no trash in the terminal.
- `Tab` completion and `man` are your best friends.
