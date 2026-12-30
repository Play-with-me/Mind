param(
    [Parameter(Mandatory = $false)]
    [ValidateSet("start", "stop", "status")]
    [string]$Action = "status",

    [int]$Port = 6008,
    [string]$ProjectPath = "c:\MInd",
    [string]$GodotExe = "C:\Users\kyuu4\AppData\Local\Programs\Godot\Godot_v4.8-stable_win64_console.exe",
    [int]$TimeoutSeconds = 15
)

$ErrorActionPreference = "Stop"
$serenaDir = Join-Path $ProjectPath ".serena"
$pidFile = Join-Path $serenaDir "lsp_pid.txt"

function Test-LspPort {
    param([int]$TargetPort)
    try {
        $client = New-Object System.Net.Sockets.TcpClient("127.0.0.1", $TargetPort)
        $client.Close()
        return $true
    } catch {
        return $false
    }
}

function Get-TrackedProcess {
    if (-not (Test-Path $pidFile)) { return $null }
    $raw = (Get-Content $pidFile -ErrorAction SilentlyContinue | Select-Object -First 1)
    $parsedPid = 0
    if ([int]::TryParse($raw, [ref]$parsedPid) -and $parsedPid -gt 0) {
        return Get-Process -Id $parsedPid -ErrorAction SilentlyContinue
    }
    return $null
}

switch ($Action) {
    "status" {
        $open = Test-LspPort -TargetPort $Port
        $proc = Get-TrackedProcess
        if ($open) {
            $pidText = if ($proc) { $proc.Id } else { "external" }
            Write-Output "LSP_STATUS=OPEN PORT=$Port PID=$pidText"
            exit 0
        } else {
            Write-Output "LSP_STATUS=OFF PORT=$Port"
            exit 1
        }
    }
    "start" {
        if (Test-LspPort -TargetPort $Port) {
            $proc = Get-TrackedProcess
            $pidText = if ($proc) { $proc.Id } else { "external" }
            Write-Output "LSP_STATUS=ALREADY_OPEN PORT=$Port PID=$pidText"
            exit 0
        }
        if (-not (Test-Path $GodotExe)) {
            Write-Error "Godot executable not found: $GodotExe"
            exit 2
        }
        if (-not (Test-Path $serenaDir)) {
            New-Item -ItemType Directory -Path $serenaDir -Force | Out-Null
        }
        $proc = Start-Process -FilePath $GodotExe `
            -ArgumentList "--editor", "--headless", "--path", $ProjectPath, "--lsp-port", "$Port" `
            -PassThru -WindowStyle Hidden
        Set-Content -Path $pidFile -Value $proc.Id -Encoding ascii

        $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
        while ((Get-Date) -lt $deadline) {
            Start-Sleep -Milliseconds 400
            if ($proc.HasExited) {
                Remove-Item $pidFile -ErrorAction SilentlyContinue
                Write-Error "Godot headless LSP exited early (ExitCode=$($proc.ExitCode))"
                exit 3
            }
            if (Test-LspPort -TargetPort $Port) {
                Write-Output "LSP_STATUS=STARTED PORT=$Port PID=$($proc.Id)"
                exit 0
            }
        }
        if (-not $proc.HasExited) { Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue }
        Remove-Item $pidFile -ErrorAction SilentlyContinue
        Write-Error "Timed out waiting for Godot LSP port $Port after ${TimeoutSeconds}s"
        exit 4
    }
    "stop" {
        $proc = Get-TrackedProcess
        if ($proc) {
            Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue
            Write-Output "LSP_STATUS=STOPPED PID=$($proc.Id)"
        } else {
            Write-Output "LSP_STATUS=NOT_RUNNING_TRACKED PORT=$Port"
        }
        Remove-Item $pidFile -ErrorAction SilentlyContinue
        exit 0
    }
}
