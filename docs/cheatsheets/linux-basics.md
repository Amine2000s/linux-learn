# Cheat sheet – Linux basics

Explanations: [lesson 01](../lessons/01-linux-command-basics.md).

## Navigate
```bash
pwd                 # where am I?
ls -la              # list everything, with details
cd /path/to/dir     # go somewhere (absolute path)
cd ..               # up one level
cd ~                # home
cd -                # previous folder
```

## Create / copy / move / delete
```bash
touch file.txt      # empty file
mkdir -p a/b/c      # nested folders
cp a.txt b.txt      # copy file
cp -r dir1 dir2     # copy folder
mv a.txt dir/       # move
mv old.txt new.txt  # rename
rm file.txt         # delete file (no undo!)
rm -r dir           # delete folder (no undo!)
rmdir dir           # delete empty folder only
```

## Read files
```bash
cat file            # print all
less file           # scroll (q to quit, /word to search)
head -n 20 file     # first 20 lines
tail -n 20 file     # last 20 lines
tail -f file        # follow a growing file (logs)
nano file           # edit (Ctrl+O save, Ctrl+X exit)
```

## Admin, pipes, redirection ([lesson 09](../lessons/09-sealing-the-golden-image.md))
```bash
# Run one command as root (administrator)
sudo command

# Send the output of cmd1 into cmd2 (pipe)
cmd1 | cmd2

# Write output into a file (replaces content) / append to it
cmd > file
cmd >> file

# Write text into a root-owned file (sudo echo > file would fail)
echo 'text' | sudo tee /etc/somefile

# Throw output away
cmd > /dev/null

# Empty a file without deleting it
sudo truncate -s 0 file

# Paste multi-line content into a file (heredoc)
sudo tee /etc/file > /dev/null <<'EOF'
line 1
line 2
EOF
```

## Editing text from the command line: sed
`sed` = **s**tream **ed**itor: reads text line by line, applies a rule, prints the result. `s/old/new/` = substitute.
```bash
# Preview: show the file with "golden" → "jump" (file NOT modified)
sed 's/golden/jump/' /etc/hosts

# Edit in place (-i): write the change into the file
sudo sed -i 's/golden/jump/' /etc/hosts

# Replace EVERY match on each line (g = global), not just the first
sed -i 's/old/new/g' file

# Edit in place but keep the original as file.bak
sed -i.bak 's/old/new/' file

# Text contains "/"? Use another separator, e.g. #
sudo sed -i 's#10.10.0.5/24#10.10.0.10/24#' /etc/netplan/50-lab-static.yaml
```

## Services (systemd)
```bash
# Is it running? Recent logs included
systemctl status ssh

# Start / stop / restart now
sudo systemctl start ssh
sudo systemctl restart ssh

# Start at every boot / don't
sudo systemctl enable myservice
sudo systemctl disable myservice
```

## Network checks ([lesson 08](../lessons/08-netplan-static-ip.md))
```bash
# Interfaces and IPs
ip a

# Routing table (where packets go)
ip route

# DNS servers in use
resolvectl status

# Apply netplan config
sudo netplan apply
```

## Help
```bash
man command         # full manual
command --help      # short summary
```

## Keyboard
| Key | Effect |
|---|---|
| `Tab` / `Tab Tab` | Complete / show options |
| `↑` `↓` | Command history |
| `Ctrl+R` | Search history |
| `Ctrl+C` | Stop command |
| `Ctrl+L` | Clear screen |
