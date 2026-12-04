# Entra and Intune Graph automation

Microsoft Graph PowerShell scripts for Entra ID and Intune. The first script is a read-only report that finds duplicate and stale managed devices, so cleanup decisions are based on data instead of guesswork.

## Prerequisites

- PowerShell 5.1 or 7
- The Microsoft Graph PowerShell modules: `Install-Module Microsoft.Graph.Authentication, Microsoft.Graph.DeviceManagement -Scope CurrentUser`
- An account that can consent to the delegated permission `DeviceManagementManagedDevices.Read.All` (read only)

## Usage

    .\scripts\Get-IntuneDeviceReport.ps1 -StaleDays 90 -OutputPath .\exports\device-report.csv

Sign-in is interactive and the script never stores credentials. It only reads data and never changes or deletes devices.

## What the report contains

1. **Duplicates:** users who have more than one device of the same operating system, or devices that share a serial number
2. **Stale devices:** devices whose last sync is older than the chosen number of days
3. A CSV with one row per flagged device: name, user, OS, serial number, last sync, days since sync and the reason it was flagged

## Safety notes

- The script is read only. Review the CSV and decide on cleanup yourself
- The CSV contains real device and user data. It is excluded by `.gitignore`, so never commit it
- A user may legitimately have a laptop and a phone, which is why duplicates are matched by operating system and serial number

## Status

These scripts have not yet been tested end to end. Try them in a non-production tenant first.
