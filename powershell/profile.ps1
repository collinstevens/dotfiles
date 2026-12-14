$pwshProfileTimer = [System.Diagnostics.Stopwatch]::StartNew()
. (Join-Path $PSScriptRoot 'performance.ps1')
Write-PwshPerformance -Event startup -Stage telemetry -DurationMs $pwshProfileTimer.Elapsed.TotalMilliseconds
$pwshStageTimer = [System.Diagnostics.Stopwatch]::StartNew()

$miseExe = (Get-Command mise -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source
if ($miseExe) {
    $miseCache = Join-Path $env:LOCALAPPDATA "mise-activate.cached.ps1"
    if (-not (Test-Path $miseCache) -or
        (Get-Item $miseCache).LastWriteTime -lt (Get-Item $miseExe).LastWriteTime -or
        -not (Select-String -Path $miseCache -Pattern $miseExe -SimpleMatch -Quiet)) {
        & $miseExe activate pwsh | Where-Object { $_ -ne '_mise_hook' -and $_ -notmatch '^\$\{Env:(Path|__MISE_ORIG_PATH)\}=' } | Set-Content $miseCache
    }
    $promptBeforeMise = $function:prompt
    . $miseCache
    if ($function:prompt -ne $promptBeforeMise) {
        $global:pwshOriginalPrompt = $promptBeforeMise
        function global:prompt {
            $function:global:prompt = $global:pwshOriginalPrompt
            _mise_hook
            & $global:pwshOriginalPrompt
        }
    }
}
Write-PwshPerformance -Event startup -Stage mise -DurationMs $pwshStageTimer.Elapsed.TotalMilliseconds
$pwshStageTimer.Restart()

$gitInstallDirectory = Split-Path (Split-Path (Get-Command git.exe -CommandType Application | Select-Object -First 1).Source -Parent) -Parent
Set-Alias -Scope Global -Name gbash -Value (Join-Path $gitInstallDirectory "bin\bash.exe")
Write-PwshPerformance -Event startup -Stage git-alias -DurationMs $pwshStageTimer.Elapsed.TotalMilliseconds

if ($global:PwshPerformance.Enabled -and (Test-Path Function:\_mise_hook)) {
    $global:PwshPerformance.MiseHook = $function:_mise_hook
    function global:_mise_hook {
        $timer = [System.Diagnostics.Stopwatch]::StartNew()
        try {
            & $global:PwshPerformance.MiseHook @args
        } finally {
            Write-PwshPerformance -Event hook -Stage mise -DurationMs $timer.Elapsed.TotalMilliseconds
        }
    }
}

$null = Register-EngineEvent -SourceIdentifier PowerShell.OnIdle -MaxTriggerCount 1 -Action {
    $timer = [System.Diagnostics.Stopwatch]::StartNew()
    try {
        Set-PSReadLineOption -BellStyle None
    } finally {
        Write-PwshPerformance -Event startup -Stage first-idle -DurationMs $timer.Elapsed.TotalMilliseconds
    }
}

function global:mktemp {
    param([string]$Prefix)
    [System.IO.Directory]::CreateTempSubdirectory($Prefix).FullName
}

function global:cddir {
    param(
        [Parameter(Mandatory, Position = 0)]
        [ValidateNotNullOrEmpty()]
        [string]$Path
    )

    $directoryPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Path)
    $directory = [System.IO.Directory]::CreateDirectory($directoryPath)
    Set-Location -LiteralPath $directory.FullName
}

function global:cdtemp {
    param([string]$Prefix)
    Set-Location -Path (mktemp $Prefix)
}

function global:cy {
    claude --remote-control --dangerously-skip-permissions @args
}

function global:cys {
    claude --remote-control --dangerously-skip-permissions --setting-sources=user @args
}

function global:cyc {
    claude --remote-control --dangerously-skip-permissions --chrome @args
}

function global:cysc {
    claude --remote-control --dangerously-skip-permissions --setting-sources=user --chrome @args
}

function global:reloadenv {
    $machineEnvironment = [Environment]::GetEnvironmentVariables("Machine")
    $userEnvironment = [Environment]::GetEnvironmentVariables("User")

    foreach ($variable in $machineEnvironment.GetEnumerator()) {
        [Environment]::SetEnvironmentVariable($variable.Key, $variable.Value, "Process")
    }

    foreach ($variable in $userEnvironment.GetEnumerator()) {
        if ($variable.Key -ne "Path") {
            [Environment]::SetEnvironmentVariable($variable.Key, $variable.Value, "Process")
        }
    }

    $machinePath = [Environment]::GetEnvironmentVariable("Path", "Machine")
    $userPath = [Environment]::GetEnvironmentVariable("Path", "User")
    $env:Path = (@($machinePath, $userPath) | Where-Object { $_ }) -join ";"

    . $PROFILE.AllUsersAllHosts

    if (Test-Path Function:\_mise_hook) {
        _mise_hook
    }
}

Write-PwshPerformance -Event startup -Stage profile-total -DurationMs $pwshProfileTimer.Elapsed.TotalMilliseconds
