$ErrorActionPreference = "Stop"

$engineDirectories = @()
$builds = Get-ItemProperty -Path "HKCU:\SOFTWARE\Epic Games\Unreal Engine\Builds" -ErrorAction SilentlyContinue
if ($builds) {
    $engineDirectories += $builds.PSObject.Properties | Where-Object { $_.Name -notlike "PS*" } | ForEach-Object { $_.Value }
}
$launcherInstalled = Join-Path $env:ProgramData "Epic\UnrealEngineLauncher\LauncherInstalled.dat"
if (Test-Path -LiteralPath $launcherInstalled) {
    $engineDirectories += (Get-Content -LiteralPath $launcherInstalled -Raw | ConvertFrom-Json).InstallationList |
        Where-Object { $_.AppName -like "UE_*" } |
        ForEach-Object { $_.InstallLocation }
}
$installedEngine = $engineDirectories |
    Where-Object { $_ -and (Test-Path -LiteralPath "$_\Engine\Binaries\Win64\UnrealEditor.exe") } |
    Select-Object -First 1

if (-not $installedEngine) {
    Write-Host "Skipped the Unreal Engine plugin for Claude: Unreal Engine is not installed"
    return
}
if (-not (Get-Command claude -CommandType Application -ErrorAction SilentlyContinue)) {
    Write-Host "Skipped the Unreal Engine plugin for Claude: claude is not installed"
    return
}

& claude plugin marketplace add anthropics/claude-plugins-official
if ($LASTEXITCODE -ne 0) {
    Write-Error "Error: unable to add the claude-plugins-official marketplace"
    exit 1
}
& claude plugin install unreal-engine-skills-for-claude-code@claude-plugins-official --scope user
if ($LASTEXITCODE -ne 0) {
    Write-Error "Error: unable to install the Unreal Engine plugin for Claude"
    exit 1
}
