# LDMS Watchdog

A PowerShell GUI watchdog that monitors the LDMS Instrument Import Console and automatically restarts it if it crashes or stops.

## What It Does

In lab environments running Process Solutions LDMS, the `LDMSInstImpConsole.exe` console app needs to stay running 24/7 for instrument data imports. This watchdog monitors the process and restarts it automatically if it goes down, with a GUI status window so operators can see what's happening.

## Features

- **Real-time monitoring** — checks process status every 60 seconds
- **Auto-restart** — immediately starts the process when it's detected as down
- **GUI status window** — shows current state, last check time, and event log
- **Post-restart verification** — runs a configurable check script after restart
- **Startup wait** — 10-minute grace period after restart before running verification
- **Logging** — writes timestamped events to `C:\Logs\LDMSWatchdog.log`
- **Runs at startup** — can be configured via Task Scheduler for auto-start on server reboot

## Usage

```powershell
# Run directly
powershell.exe -ExecutionPolicy Bypass -File "LDMSInstImpConsole-Watchdog-GUI.ps1"
```

### Auto-Start on Boot

Create a scheduled task to start the watchdog when the server boots:

```powershell
$action = New-ScheduledTaskAction -Execute "powershell.exe" `
    -Argument "-ExecutionPolicy Bypass -WindowStyle Hidden -File `"C:\Scripts\LDMSInstImpConsole-Watchdog-GUI.ps1`""
$trigger = New-ScheduledTaskTrigger -AtLogOn
Register-ScheduledTask -TaskName "LDMS Watchdog" -Action $action -Trigger $trigger -RunLevel Highest
```

## Adapting for Other Programs

The script is designed to be reusable. To monitor a different application, copy the script and change these variables at the top:

```powershell
$ProcessName    = "YourAppName"           # Process name (no .exe)
$ProcessPath    = "C:\Path\To\YourApp.exe"
$WorkingDir     = "C:\Path\To\"
$LogFile        = "C:\Logs\YourApp-Watchdog.log"
```

## Requirements

- Windows Server / Windows 10+
- PowerShell 5.1+
- Administrator privileges

## Built With

- PowerShell
- Windows Forms (.NET)
