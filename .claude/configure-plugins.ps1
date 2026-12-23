$ErrorActionPreference = "Stop"

if (-not (Get-Command claude -CommandType Application -ErrorAction SilentlyContinue)) {
    Write-Host "Skipped Claude plugins: claude is not installed"
    return
}

& claude plugin marketplace add anthropics/claude-plugins-official
if ($LASTEXITCODE -ne 0) {
    Write-Error "Error: unable to add the claude-plugins-official marketplace"
    exit 1
}

& claude plugin install unreal-engine-skills-for-claude-code@claude-plugins-official --scope user
if ($LASTEXITCODE -ne 0) {
    Write-Error "Error: unable to install the Unreal Engine plugin for Claude Code"
    exit 1
}
