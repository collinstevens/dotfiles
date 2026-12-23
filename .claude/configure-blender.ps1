$ErrorActionPreference = "Stop"

$blenderRoot = Join-Path $env:ProgramFiles "Blender Foundation"
$installation = Get-ChildItem -Path $blenderRoot -Directory -Filter "Blender *" -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -match '^Blender \d+\.\d+$' -and (Test-Path -LiteralPath (Join-Path $_.FullName "blender.exe")) } |
    Select-Object FullName, @{ Name = "Version"; Expression = { [version]($_.Name -replace '^Blender ', '') } } |
    Where-Object Version -ge ([version]"5.1") |
    Sort-Object Version |
    Select-Object -Last 1
if (-not $installation) {
    Write-Host "Skipped the Blender MCP server: Blender 5.1 or newer is not installed"
    return
}
if (-not (Get-Command claude -CommandType Application -ErrorAction SilentlyContinue)) {
    Write-Host "Skipped the Blender MCP server: claude is not installed"
    return
}
if (Get-Process -Name blender -ErrorAction SilentlyContinue) {
    Write-Warning "Skipped the Blender MCP server: close Blender and rerun the installer"
    return
}

$blender = Join-Path $installation.FullName "blender.exe"
$repositoryId = "lab_blender_org"

function Invoke-Blender {
    $output = & $blender @args 2>&1 | Out-String
    if ($LASTEXITCODE -ne 0) {
        throw "blender.exe failed with exit code ${LASTEXITCODE}: $output"
    }
    $output
}

$repositoryPattern = "(?ms)^${repositoryId}:.*?directory: `"(.+?)`""
if ((Invoke-Blender --command extension repo-list) -notmatch $repositoryPattern) {
    Invoke-Blender --online-mode --command extension repo-add --name "Blender Lab" --url "https://lab.blender.org/" $repositoryId | Out-Null
    if ((Invoke-Blender --command extension repo-list) -notmatch $repositoryPattern) {
        throw "Unable to find the Blender Lab extension repository after adding it"
    }
}
if (-not (Test-Path -LiteralPath (Join-Path $Matches[1] "mcp\blender_manifest.toml"))) {
    Invoke-Blender --online-mode --command extension install --sync --enable "$repositoryId.mcp" | Out-Null
}

$configurePreferences = @"
import bpy
import pathlib
import tomllib
bpy.ops.preferences.addon_enable(module='bl_ext.$repositoryId.mcp')
import bl_ext.$repositoryId.mcp as addon
preferences = bpy.context.preferences
preferences.system.use_online_access = True
preferences.addons[addon.__name__].preferences.use_autostart = True
bpy.ops.wm.save_userpref()
manifest = pathlib.Path(addon.__file__).with_name('blender_manifest.toml')
print('MCP_ADDON_VERSION=' + tomllib.loads(manifest.read_text(encoding='utf-8'))['version'])
"@
$preferencesOutput = Invoke-Blender --background --python-exit-code 1 --python-expr $configurePreferences
if ($preferencesOutput -notmatch 'MCP_ADDON_VERSION=(\d+(?:\.\d+)+)') {
    throw "Unable to read the Blender MCP add-on version: $preferencesOutput"
}
$serverTag = "v$($Matches[1])"

$serverCheckout = Join-Path $HOME "blender_mcp"
if (-not (Test-Path -LiteralPath $serverCheckout)) {
    & git -c advice.detachedHead=false clone --quiet --branch $serverTag https://projects.blender.org/lab/blender_mcp.git $serverCheckout
    if ($LASTEXITCODE -ne 0) {
        throw "Unable to clone the Blender MCP server"
    }
} elseif ((& git -C $serverCheckout describe --tags --exact-match 2>$null) -ne $serverTag) {
    & git -C $serverCheckout fetch --quiet --tags origin
    if ($LASTEXITCODE -ne 0) {
        throw "Unable to fetch the Blender MCP server"
    }
    & git -C $serverCheckout -c advice.detachedHead=false checkout --quiet $serverTag
    if ($LASTEXITCODE -ne 0) {
        throw "Unable to check out Blender MCP server $serverTag"
    }
}

& claude mcp remove --scope user blender *> $null
& claude mcp add --scope user blender -e "BLENDER_PATH=$blender" -- uv --directory (Join-Path $serverCheckout "mcp") run blender-mcp
if ($LASTEXITCODE -ne 0) {
    throw "Unable to add the Blender MCP server"
}
Write-Host "Configured the Blender MCP server $serverTag for $blender"
