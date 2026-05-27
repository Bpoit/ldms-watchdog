# LDMSInstImpConsole-Watchdog-GUI.ps1

$ProcessName    = "LDMSInstImpConsole"
$ProcessPath    = "C:\Program Files (x86)\Process Solutions\LDMS\Instrument Import\LDMSInstImpConsole.exe"
$WorkingDir     = "C:\Program Files (x86)\Process Solutions\LDMS\Instrument Import\"
$CheckScript    = "C:\Scripts\Check-LDMSConsole.ps1"
$CheckInterval  = 60    # 1 minute between routine checks
$StartupWait    = 600   # 10 minutes before running Check-LDMSConsole after a restart
$LogFile        = "C:\Logs\LDMSWatchdog.log"

$logDir = Split-Path $LogFile -Parent
if (!(Test-Path $logDir)) { New-Item -ItemType Directory -Path $logDir | Out-Null }

# ─── Build the GUI ────────────────────────────────────────────────────────────
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$form = New-Object System.Windows.Forms.Form
$form.Text = "LDMS Console Watchdog"
$form.Size = New-Object System.Drawing.Size(520, 420)
$form.StartPosition = "CenterScreen"
$form.FormBorderStyle = "FixedSingle"
$form.MaximizeBox = $false

$statusLabel = New-Object System.Windows.Forms.Label
$statusLabel.Location = New-Object System.Drawing.Point(15, 15)
$statusLabel.Size = New-Object System.Drawing.Size(485, 30)
$statusLabel.Font = New-Object System.Drawing.Font("Segoe UI", 12, [System.Drawing.FontStyle]::Bold)
$statusLabel.Text = "Status: Initializing..."
$form.Controls.Add($statusLabel)

$procLabel = New-Object System.Windows.Forms.Label
$procLabel.Location = New-Object System.Drawing.Point(15, 50)
$procLabel.Size = New-Object System.Drawing.Size(485, 22)
$procLabel.Font = New-Object System.Drawing.Font("Segoe UI", 10)
$procLabel.Text = "Monitoring: $ProcessName"
$form.Controls.Add($procLabel)

$lastCheckLabel = New-Object System.Windows.Forms.Label
$lastCheckLabel.Location = New-Object System.Drawing.Point(15, 75)
$lastCheckLabel.Size = New-Object System.Drawing.Size(485, 22)
$lastCheckLabel.Font = New-Object System.Drawing.Font("Segoe UI", 9)
$lastCheckLabel.Text = "Last check: --"
$form.Controls.Add($lastCheckLabel)

$nextCheckLabel = New-Object System.Windows.Forms.Label
$nextCheckLabel.Location = New-Object System.Drawing.Point(15, 97)
$nextCheckLabel.Size = New-Object System.Drawing.Size(485, 22)
$nextCheckLabel.Font = New-Object System.Drawing.Font("Segoe UI", 9)
$nextCheckLabel.Text = "Next check: --"
$form.Controls.Add($nextCheckLabel)

$logBox = New-Object System.Windows.Forms.TextBox
$logBox.Location = New-Object System.Drawing.Point(15, 130)
$logBox.Size = New-Object System.Drawing.Size(485, 200)
$logBox.Multiline = $true
$logBox.ScrollBars = "Vertical"
$logBox.ReadOnly = $true
$logBox.Font = New-Object System.Drawing.Font("Consolas", 9)
$logBox.BackColor = [System.Drawing.Color]::Black
$logBox.ForeColor = [System.Drawing.Color]::LightGreen
$form.Controls.Add($logBox)

$checkBtn = New-Object System.Windows.Forms.Button
$checkBtn.Location = New-Object System.Drawing.Point(15, 340)
$checkBtn.Size = New-Object System.Drawing.Size(120, 30)
$checkBtn.Text = "Check Now"
$form.Controls.Add($checkBtn)

$exitBtn = New-Object System.Windows.Forms.Button
$exitBtn.Location = New-Object System.Drawing.Point(380, 340)
$exitBtn.Size = New-Object System.Drawing.Size(120, 30)
$exitBtn.Text = "Stop && Exit"
$form.Controls.Add($exitBtn)

# ─── Helpers ──────────────────────────────────────────────────────────────────
function Write-Log($msg) {
    $stamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    "$stamp  $msg" | Out-File -FilePath $LogFile -Append -Encoding utf8
    $logBox.AppendText("$stamp  $msg`r`n")
}

function Set-Status($text, $color) {
    $statusLabel.Text = "Status: $text"
    $statusLabel.ForeColor = $color
    [System.Windows.Forms.Application]::DoEvents()
}

# Tracks when (if ever) we need to run the post-restart check
$script:postRestartCheckTime = $null

function Do-Check {
    $now = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $lastCheckLabel.Text = "Last check: $now"

    Set-Status "Checking..." ([System.Drawing.Color]::DarkOrange)
    $proc = Get-Process -Name $ProcessName -ErrorAction SilentlyContinue

    if ($proc) {
        Set-Status "Running (PID $($proc.Id))" ([System.Drawing.Color]::Green)
        Write-Log "$ProcessName is running (PID $($proc.Id))."
    } else {
        # IMMEDIATELY try to restart
        Set-Status "NOT RUNNING - Restarting NOW..." ([System.Drawing.Color]::Red)
        Write-Log "$ProcessName not running. Starting immediately..."

        # Verify path before trying
        if (-not (Test-Path $ProcessPath)) {
            Write-Log "ERROR: Cannot find executable at $ProcessPath"
            Set-Status "ERROR: Executable not found" ([System.Drawing.Color]::Red)
            return
        }

        try {
            Start-Process -FilePath $ProcessPath -WorkingDirectory $WorkingDir
            Write-Log "Start command issued successfully."
        } catch {
            Write-Log "ERROR starting process: $_"
            Set-Status "ERROR starting process" ([System.Drawing.Color]::Red)
            return
        }

        # Quick verify within 5 seconds so user sees instant feedback
        Start-Sleep -Seconds 5
        $proc = Get-Process -Name $ProcessName -ErrorAction SilentlyContinue
        if ($proc) {
            Set-Status "Restarted (PID $($proc.Id)) - verify check in 10 min" ([System.Drawing.Color]::Green)
            Write-Log "$ProcessName restarted successfully (PID $($proc.Id))."
        } else {
            Set-Status "Started - awaiting confirmation..." ([System.Drawing.Color]::DarkOrange)
            Write-Log "Process not yet visible - will verify in 10 min."
        }

        # Schedule the post-restart Check-LDMSConsole run for 10 min later
        $script:postRestartCheckTime = (Get-Date).AddSeconds($StartupWait)
        Write-Log "Scheduled Check-LDMSConsole to run at $($script:postRestartCheckTime.ToString('HH:mm:ss'))"
    }
}

function Run-PostRestartCheck {
    Write-Log "Running post-restart verification ($CheckScript)..."
    if (Test-Path $CheckScript) {
        try {
            & $CheckScript
            Write-Log "Check-LDMSConsole completed."
        } catch {
            Write-Log "ERROR running Check-LDMSConsole: $_"
        }
    } else {
        Write-Log "WARNING: $CheckScript not found."
    }
    $script:postRestartCheckTime = $null
}

# ─── Timer ────────────────────────────────────────────────────────────────────
$script:nextCheckTime = (Get-Date).AddSeconds($CheckInterval)

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 1000

$timer.Add_Tick({
    $now = Get-Date

    # Is it time to run the post-restart Check-LDMSConsole?
    if ($script:postRestartCheckTime -and $now -ge $script:postRestartCheckTime) {
        Run-PostRestartCheck
    }

    # Is it time for a routine check?
    $remaining = [int]($script:nextCheckTime - $now).TotalSeconds
    if ($remaining -le 0) {
        Do-Check
        $script:nextCheckTime = (Get-Date).AddSeconds($CheckInterval)
    } else {
        $mins = [math]::Floor($remaining / 60)
        $secs = $remaining % 60
        $nextCheckLabel.Text = "Next check in: ${mins}m ${secs}s"
    }
})

$checkBtn.Add_Click({
    Do-Check
    $script:nextCheckTime = (Get-Date).AddSeconds($CheckInterval)
})

$exitBtn.Add_Click({
    $timer.Stop()
    Write-Log "Watchdog stopped by user."
    $form.Close()
})

# ─── Start ────────────────────────────────────────────────────────────────────
Write-Log "Watchdog GUI started. Check interval: $($CheckInterval/60) min. Post-restart wait: $($StartupWait/60) min."
Do-Check
$script:nextCheckTime = (Get-Date).AddSeconds($CheckInterval)
$timer.Start()

[void]$form.ShowDialog()
$timer.Stop()
