# Where the wall-clock time goes in one run. Same as latency.sh. Starts no agent.
#   scripts/latency.ps1 [events.jsonl]            (the last request of a Copilot CLI session; default: the newest session)
param([string]$Capture = '')
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
$OutputEncoding = [Text.UTF8Encoding]::new($false)
Set-Location (Join-Path $PSScriptRoot '..')
$agent = 'copilot'
if ($agent -eq 'copilot') {
  if (-not $Capture) {
    $croot = if ($env:COPILOT_HOME) { $env:COPILOT_HOME } else { "$env:USERPROFILE/.copilot" }
    $Capture = (Get-ChildItem "$croot/session-state/*/events.jsonl" | Sort-Object LastWriteTime -Descending | Select-Object -First 1).FullName
  }
  jq -s -r -f scripts/lib/latency-copilot.jq $Capture
  exit 0
}
