# Cheat sheet – Hyper-V PowerShell

Explanations: [lesson 02](../lessons/02-hyper-v-essentials.md), [lesson 04](../lessons/04-hyper-v-networking-under-the-hood.md).
Run in PowerShell as admin, or as a member of the **Hyper-V Administrators** group.

## PowerShell basics

Every command (**cmdlet**) is named **Verb-Noun**: `New-` create, `Get-` show, `Set-` change, `Remove-` delete, `Start-`/`Stop-`.
"**Item**" = a generic thing: file, folder, registry key… (`-ItemType` says which).

```powershell
# Create a folder (and missing parents; no error if it exists) — like Linux "mkdir -p"
New-Item -ItemType Directory -Force C:\HyperV\VMs\jump

# Create an empty file — like Linux "touch"
New-Item -ItemType File C:\temp\notes.txt

# Show examples for any cmdlet
Get-Help New-Item -Examples

# List a cmdlet's parameters (avoids typos like -InternalIPInterfacePrefix)
Get-Help New-NetNat -Parameter *
```
`` ` `` at the end of a line = the command continues on the next line. **Tab** completes command and parameter names.

## Setup (one time)
```powershell
Enable-WindowsOptionalFeature -Online -FeatureName Microsoft-Hyper-V -All   # enable, then reboot
Add-LocalGroupMember -SID S-1-5-32-578 -Member $env:USERNAME  # join Hyper-V Administrators by SID (works in any language; sign out/in)
```

## Lab network (Internal switch + NAT)
```powershell
New-VMSwitch -Name "LabSwitch" -SwitchType Internal
New-NetIPAddress -IPAddress 10.10.0.1 -PrefixLength 24 -InterfaceAlias "vEthernet (LabSwitch)"
New-NetNat -Name "LabNAT" -InternalIPInterfaceAddressPrefix 10.10.0.0/24

Get-VMSwitch; Get-NetNat                                     # check
Add-NetNatStaticMapping -NatName LabNAT -Protocol TCP `
  -ExternalIPAddress 0.0.0.0 -ExternalPort 8080 `
  -InternalIPAddress 10.10.0.20 -InternalPort 80             # port forward (optional)
```

## Create a VM
```powershell
New-VM -Name "vm1" -Generation 2 -MemoryStartupBytes 1GB `
  -NewVHDPath "C:\HyperV\VMs\vm1.vhdx" -NewVHDSizeBytes 20GB -SwitchName "LabSwitch"
Set-VMProcessor vm1 -Count 2
Set-VMMemory vm1 -DynamicMemoryEnabled $true -MinimumBytes 512MB -MaximumBytes 2GB
Set-VMFirmware vm1 -SecureBootTemplate MicrosoftUEFICertificateAuthority   # Linux!
Set-VM vm1 -AutomaticStartAction Nothing -AutomaticStopAction Save         # laptop-friendly

# Differencing disk on top of a golden image
New-VHD -Path "C:\HyperV\VMs\vm1.vhdx" -ParentPath "C:\HyperV\Base\ubuntu-base.vhdx" -Differencing
```

## Lifecycle
```powershell
Get-VM                                   # list + state
Start-VM vm1; Stop-VM vm1; Restart-VM vm1
Save-VM vm1                              # freeze to disk (like hibernate)
Get-VM | Where-Object State -eq Running | Save-VM   # save everything running
vmconnect localhost vm1                  # open the VM's screen
Remove-VM vm1 -Force                     # deletes config only — VHDX stays
```

## Checkpoints
```powershell
Checkpoint-VM vm1 -SnapshotName "clean"
Get-VMSnapshot vm1
Restore-VMSnapshot -VMName vm1 -Name "clean" -Confirm:$false
Remove-VMSnapshot -VMName vm1 -Name "clean"
```

## Inspect
```powershell
Get-VM vm1 | Format-List *               # every property
Get-VMMemory vm1; Get-VMFirmware vm1; Get-VMProcessor vm1
Get-VMNetworkAdapter vm1 | Select-Object VMName, SwitchName, MacAddress, IPAddresses
```

## Laptop / power
```powershell
powercfg /a                                                     # available sleep states
powercfg /batteryreport /output "$env:USERPROFILE\Desktop\battery.html"
```
