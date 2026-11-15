<#
.SYNOPSIS
    Create one lab VM from the golden image and give it its own hostname + IP.

.DESCRIPTION
    Runs on: Windows (normal PowerShell, user in "Hyper-V Administrators").
    Automates what was done by hand for "jump" (lab/phase-0-foundation.md, section 5):
      1. differencing disk on top of C:\HyperV\Base\ubuntu-base.vhdx
      2. VM: Gen 2, LabSwitch, CPU/RAM, Secure Boot for Linux, no auto start/checkpoints
      3. boot it, wait for the fresh-clone IP 10.10.0.5, then for a real SSH key login
      4. over SSH: set hostname, fix /etc/hosts, change the IP in netplan, reboot
      5. wait until it answers on its final IP, log in once there (saves its fingerprint)
    Create clones ONE AT A TIME: every fresh clone boots with 10.10.0.5.
    No password prompts: the golden image trusts the Windows SSH key and gives
    "server" passwordless sudo (docs/decisions/ADR-007-lab-ssh-key-and-passwordless-sudo.md).

.EXAMPLE
    .\new-labvm.ps1 -Name backup -IP 10.10.0.11
    .\new-labvm.ps1 -Name app1 -IP 10.10.0.33 -CPU 2 -MaxMemoryGB 1.5
#>

param(
    # VM name in Hyper-V = hostname inside Linux
    [Parameter(Mandatory)] [string] $Name,
    # Final IP of the VM (see docs/decisions/ADR-005-ip-addressing-plan.md)
    [Parameter(Mandatory)] [string] $IP,
    # Number of virtual CPUs
    [int] $CPU = 1,
    # Dynamic memory range
    [double] $MinMemoryGB = 0.5,
    [double] $MaxMemoryGB = 1
)

$ErrorActionPreference = "Stop"          # stop the script at the first error

$GoldenDisk = "C:\HyperV\Base\ubuntu-base.vhdx"
$VMRoot     = "C:\HyperV\VMs"
$Switch     = "LabSwitch"
$FreshIP    = "10.10.0.5"                # address every fresh clone boots with
$User       = "server"                   # admin user created in the golden image

# Wait until Hyper-V (via the KVP daemon) reports that $VMName has address $Address
function Wait-ForIP($VMName, $Address, $TimeoutSec = 180) {
    Write-Host "Waiting for $VMName to answer on $Address ..."
    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    while ((Get-Date) -lt $deadline) {
        $ips = (Get-VMNetworkAdapter -VMName $VMName).IPAddresses
        if ($ips -contains $Address) { Write-Host "  -> $VMName is up on $Address"; return }
        Start-Sleep -Seconds 5
    }
    throw "$VMName did not get $Address within $TimeoutSec seconds - check its console: vmconnect localhost $VMName"
}

# Wait until something accepts TCP connections on $Address:$Port (e.g. the SSH server on 22).
# Having an IP is not enough: on a clone's first boot, sshd starts only after new host keys are generated.
function Wait-ForPort($Address, $Port, $TimeoutSec = 180) {
    Write-Host "Waiting for port $Port on $Address ..."
    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    while ((Get-Date) -lt $deadline) {
        $tcp = New-Object System.Net.Sockets.TcpClient
        try {
            # try to connect, give up after 2 seconds
            if ($tcp.ConnectAsync($Address, $Port).Wait(2000) -and $tcp.Connected) {
                Write-Host "  -> port $Port is open"; return
            }
        } catch { }                       # "connection refused" -> not ready yet, try again
        finally { $tcp.Close() }
        Start-Sleep -Seconds 3
    }
    throw "Nothing listening on ${Address}:$Port after $TimeoutSec seconds"
}

# Wait until a real SSH login with the key works (open port != SSH ready: on a clone's first
# boot sshd is still starting, and a login at that moment gets "Connection closed").
# BatchMode=yes -> never prompt for anything, just fail and retry.
function Wait-ForSSH($Address, $TimeoutSec = 120) {
    Write-Host "Waiting for a working SSH login on $Address ..."
    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    while ((Get-Date) -lt $deadline) {
        $ErrorActionPreference = "Continue"      # PS 5.1: ssh's stderr must not stop the script
        ssh -o BatchMode=yes -o ConnectTimeout=5 -o StrictHostKeyChecking=accept-new "$User@$Address" true 2>&1 | Out-Null
        $ok = ($LASTEXITCODE -eq 0)
        $ErrorActionPreference = "Stop"
        if ($ok) { Write-Host "  -> SSH login works"; return }
        Start-Sleep -Seconds 3
    }
    throw "No working SSH key login on $Address after $TimeoutSec seconds"
}

# --- Safety checks ---------------------------------------------------------

# Refuse to overwrite an existing VM
if (Get-VM -Name $Name -ErrorAction SilentlyContinue) {
    throw "A VM named '$Name' already exists. Remove it first or pick another name."
}

# Refuse if another running VM is still sitting on the fresh-clone address (would conflict)
$busy = Get-VM | Where-Object State -eq Running |
        Where-Object { (Get-VMNetworkAdapter -VMName $_.Name).IPAddresses -contains $FreshIP }
if ($busy) {
    throw "VM '$($busy.Name)' is still using $FreshIP. Finish configuring it first."
}

# --- 1. Differencing disk ----------------------------------------------------

$VMDir  = Join-Path $VMRoot $Name
$VMDisk = Join-Path $VMDir "$Name.vhdx"

# Folder for this VM's disk
New-Item -ItemType Directory -Force $VMDir | Out-Null

# Child disk: stores only this VM's changes on top of the read-only golden disk
New-VHD -Path $VMDisk -ParentPath $GoldenDisk -Differencing | Out-Null
Write-Host "Created differencing disk $VMDisk"

# --- 2. The VM ---------------------------------------------------------------

# Gen 2 VM using that disk, plugged into LabSwitch (config under C:\HyperV\VMs\<Name>)
New-VM -Name $Name -Generation 2 -MemoryStartupBytes ([int64]($MaxMemoryGB * 1GB)) `
       -Path $VMRoot -VHDPath $VMDisk -SwitchName $Switch | Out-Null

# Virtual CPUs
Set-VMProcessor -VMName $Name -Count $CPU

# Dynamic memory between min and max
Set-VMMemory -VMName $Name -DynamicMemoryEnabled $true `
             -MinimumBytes ([int64]($MinMemoryGB * 1GB)) -MaximumBytes ([int64]($MaxMemoryGB * 1GB))

# Laptop-friendly: no automatic checkpoints, no auto start, save state when Windows shuts down
Set-VM -Name $Name -AutomaticCheckpointsEnabled $false -AutomaticStartAction Nothing -AutomaticStopAction Save

# Let Linux boot under Secure Boot
Set-VMFirmware -VMName $Name -SecureBootTemplate MicrosoftUEFICertificateAuthority
Write-Host "Created VM $Name ($CPU vCPU, $MinMemoryGB-$MaxMemoryGB GB)"

# --- 3. First boot on the fresh-clone IP -------------------------------------

Start-VM -Name $Name
Wait-ForIP $Name $FreshIP

# The IP comes up before the SSH server: wait until port 22 really accepts connections
Wait-ForPort $FreshIP 22

# Forget the previous clone's fingerprint for 10.10.0.5 (each clone has new host keys).
# ssh-keygen prints "not found" on stderr when there's nothing to remove; Windows PowerShell 5.1
# turns any stderr text into an error, which "Stop" would treat as fatal -> relax it for this one line.
$ErrorActionPreference = "Continue"
ssh-keygen -R $FreshIP 2>&1 | Out-Null
# Same for the final IP: if this VM existed before (recreated), its old fingerprint is stale too
ssh-keygen -R $IP 2>&1 | Out-Null
$ErrorActionPreference = "Stop"

# Port open is not enough: wait until a real key login succeeds
Wait-ForSSH $FreshIP

# --- 4. Hostname + IP, over SSH ----------------------------------------------

# Commands run inside the VM, in one SSH session:
#   hostnamectl  -> set the hostname
#   sed /etc/hosts -> "127.0.1.1 golden" becomes "127.0.1.1 <Name>"
#   sed netplan    -> 10.10.0.5/24 becomes <IP>/24
#   reboot       -> comes back with the new name and IP (SSH disconnects, that's expected)
$remote = "sudo hostnamectl set-hostname $Name && " +
          "sudo sed -i 's/golden/$Name/' /etc/hosts && " +
          "sudo sed -i 's#$FreshIP/24#$IP/24#' /etc/netplan/50-lab-static.yaml && " +
          "sudo reboot"

Write-Host "Connecting to $User@$FreshIP (SSH key, passwordless sudo)"
# BatchMode: key only, never prompt. The reboot drops the connection (exit code 255) -> expected.
$ErrorActionPreference = "Continue"
ssh -o BatchMode=yes "$User@$FreshIP" $remote 2>&1 | ForEach-Object { "$_" }
$ErrorActionPreference = "Stop"

# --- 5. Back on its final IP -------------------------------------------------

# If the SSH step failed, the VM stays on 10.10.0.5 and this wait times out
Wait-ForIP $Name $IP

# Log in once on the final IP: proves SSH works there, and saves the clone's fingerprint
# under that IP (accept-new), so the first manual "ssh server@<IP>" asks no question
Wait-ForSSH $IP
Write-Host ""
Write-Host "Done: $Name is ready. Connect with:  ssh $User@$IP"
