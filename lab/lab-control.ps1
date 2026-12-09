<#
.SYNOPSIS
    VMware Workstation controller for the RHCSA EX200 (v10) 2-VM Exam Lab.
.EXAMPLE
    .\lab-control.ps1 -Action Open
    .\lab-control.ps1 -Action Snapshot
    .\lab-control.ps1 -Action Reset
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('Open', 'Start', 'Stop', 'Snapshot', 'Reset', 'Status')]
    [string]$Action,

    [string]$SnapshotName = 'clean-exam-start'
)

$ErrorActionPreference = 'Stop'

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $ScriptDir) { $ScriptDir = $PSScriptRoot }
Set-Location -Path $ScriptDir

$VmwareDir = 'C:\Program Files (x86)\VMware\VMware Workstation'
$VmwareExe = Join-Path -Path $VmwareDir -Child 'vmware.exe'
$VmrunExe  = Join-Path -Path $VmwareDir -Child 'vmrun.exe'

$Vms = @(
    [PSCustomObject]@{ Name = 'node1'; Vmx = 'C:\RHCSA-Lab\vms\node1\node1.vmx' },
    [PSCustomObject]@{ Name = 'node2'; Vmx = 'C:\RHCSA-Lab\vms\node2\node2.vmx' }
)

if (-not (Test-Path -Path $VmrunExe)) {
    throw "VMware Workstation vmrun.exe not found at $VmrunExe"
}

switch ($Action) {
    'Open' {
        Write-Output 'Opening node1 and node2 in VMware Workstation...'
        foreach ($vm in $Vms) {
            Start-Process -FilePath $VmwareExe -ArgumentList "`"$($vm.Vmx)`""
            Start-Sleep -Seconds 2
        }
    }
    'Start' {
        foreach ($vm in $Vms) {
            Write-Output "Starting $($vm.Name)..."
            & $VmrunExe -T ws start $vm.Vmx gui
        }
    }
    'Stop' {
        foreach ($vm in $Vms) {
            Write-Output "Stopping $($vm.Name)..."
            & $VmrunExe -T ws stop $vm.Vmx soft
        }
    }
    'Snapshot' {
        foreach ($vm in $Vms) {
            Write-Output "Creating snapshot '$SnapshotName' on $($vm.Name)..."
            & $VmrunExe -T ws snapshot $vm.Vmx $SnapshotName
        }
    }
    'Reset' {
        foreach ($vm in $Vms) {
            Write-Output "Reverting $($vm.Name) to snapshot '$SnapshotName'..."
            & $VmrunExe -T ws revertToSnapshot $vm.Vmx $SnapshotName
            & $VmrunExe -T ws start $vm.Vmx gui
        }
        Write-Output 'Lab reset complete. Start your 180-minute timer!'
    }
    'Status' {
        & $VmrunExe -T ws list
    }
}
