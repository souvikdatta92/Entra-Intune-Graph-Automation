<#
.SYNOPSIS
    Read-only report of duplicate and stale Intune managed devices.

.DESCRIPTION
    Connects to Microsoft Graph with the read-only permission
    DeviceManagementManagedDevices.Read.All and flags:
      - devices that share a serial number
      - users with more than one device of the same operating system
      - devices whose last sync is older than StaleDays
    Writes the flagged devices to a CSV. Nothing is changed or deleted.

.PARAMETER StaleDays
    Devices not synced for more than this many days are flagged. Default 90.

.PARAMETER OutputPath
    Where to write the CSV report. Default .\exports\device-report.csv

.EXAMPLE
    .\Get-IntuneDeviceReport.ps1 -StaleDays 90 -OutputPath .\exports\device-report.csv
#>
[CmdletBinding()]
param(
    [ValidateRange(1, 3650)] [int] $StaleDays = 90,
    [string] $OutputPath = ".\exports\device-report.csv"
)

$ErrorActionPreference = "Stop"

Connect-MgGraph -Scopes "DeviceManagementManagedDevices.Read.All" -NoWelcome

$devices = Get-MgDeviceManagementManagedDevice -All |
    Select-Object DeviceName, UserPrincipalName, OperatingSystem, SerialNumber, LastSyncDateTime

$cutoff  = (Get-Date).AddDays(-$StaleDays)
$flagged = @{}

function Add-Flag {
    param($Device, [string] $Reason)
    $key = "$($Device.DeviceName)|$($Device.SerialNumber)|$($Device.UserPrincipalName)"
    if (-not $flagged.ContainsKey($key)) {
        $days = if ($Device.LastSyncDateTime) { [int]((Get-Date) - $Device.LastSyncDateTime).TotalDays } else { $null }
        $flagged[$key] = [pscustomobject]@{
            DeviceName    = $Device.DeviceName
            User          = $Device.UserPrincipalName
            OS            = $Device.OperatingSystem
            SerialNumber  = $Device.SerialNumber
            LastSync      = $Device.LastSyncDateTime
            DaysSinceSync = $days
            Reasons       = New-Object System.Collections.Generic.List[string]
        }
    }
    if (-not $flagged[$key].Reasons.Contains($Reason)) { $flagged[$key].Reasons.Add($Reason) }
}

# Stale devices
foreach ($d in $devices) {
    if ($d.LastSyncDateTime -and $d.LastSyncDateTime -lt $cutoff) {
        Add-Flag -Device $d -Reason "Stale (no sync for more than $StaleDays days)"
    }
}

# Duplicate serial numbers (ignore blanks and common placeholder values)
$placeholders = @("", "0", "Unknown", "Default string", "To Be Filled By O.E.M.")
$devices |
    Where-Object { $_.SerialNumber -and $placeholders -notcontains $_.SerialNumber } |
    Group-Object SerialNumber |
    Where-Object Count -gt 1 |
    ForEach-Object { $_.Group | ForEach-Object { Add-Flag -Device $_ -Reason "Duplicate serial number" } }

# Same user with several devices of the same OS
$devices |
    Where-Object UserPrincipalName |
    Group-Object UserPrincipalName, OperatingSystem |
    Where-Object Count -gt 1 |
    ForEach-Object { $_.Group | ForEach-Object { Add-Flag -Device $_ -Reason "User has multiple $($_.OperatingSystem) devices" } }

$report = $flagged.Values | ForEach-Object {
    $_ | Add-Member -NotePropertyName Reason -NotePropertyValue ($_.Reasons -join "; ") -PassThru
} | Select-Object DeviceName, User, OS, SerialNumber, LastSync, DaysSinceSync, Reason |
    Sort-Object User, DeviceName

$dir = Split-Path $OutputPath -Parent
if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
$report | Export-Csv -Path $OutputPath -NoTypeInformation -Encoding utf8

Write-Output "Devices scanned: $($devices.Count). Devices flagged: $(@($report).Count). Report: $OutputPath"
Disconnect-MgGraph | Out-Null