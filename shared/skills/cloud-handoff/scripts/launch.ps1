param(
    [Parameter(Mandatory)] [string] $PromptFile,
    [Parameter(Mandatory)] [string] $Name,
    [string] $Model = 'claude-opus-5-5',
    [string] $Effort = 'medium',
    [Parameter(ValueFromRemainingArguments)] [string[]] $ExtraArgs
)

$prompt = Get-Content -Raw -LiteralPath $PromptFile
& claude --cloud $prompt --name $Name --model $Model --effort $Effort @ExtraArgs
$code = $LASTEXITCODE
if ($code -ne 0) {
    Read-Host "claude exited with code $code. Press Enter to close"
}
exit $code
