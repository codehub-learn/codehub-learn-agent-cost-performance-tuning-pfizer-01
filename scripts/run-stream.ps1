# One triage run, then the latency report. Same as run-stream.sh. This uses quota.
#   scripts/run-stream.ps1 <none|readme|capped|open|seq|par>
# The latency report is read from the session's events file. Environment: STREAM_TAG=-1 adds a suffix to the file names. There is no early cancel.
# Not verified by the build: the build never starts Copilot CLI.
param([Parameter(Mandatory)][ValidateSet('none', 'readme', 'capped', 'open', 'seq', 'par')][string]$Mode)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
$OutputEncoding = [Text.UTF8Encoding]::new($false)
Set-Location (Join-Path $PSScriptRoot '..')
$utf8 = [Text.UTF8Encoding]::new($false)
$tag = $env:STREAM_TAG; $stopAfter = if ($env:STOP_AFTER) { [int]$env:STOP_AFTER } else { 0 }
$tools = if ($Mode -in 'capped', 'open') { 'Read Grep Glob' } else { 'Read' }
& "$PSScriptRoot/prepare-work.ps1" | Out-Null
Copy-Item "scripts/lib/triage-prompt-$Mode.txt" ../triage-work/triage-prompt.txt
if ($Mode -in 'readme', 'capped', 'open', 'seq', 'par') {
  $d = 'data/mockito'; $w = '../triage-work/repo-docs'
  New-Item -ItemType Directory -Force "$w/.github", "$w/doc", "$w/src" | Out-Null
  Copy-Item "$d/README.md" $w
  Copy-Item "$d/.github/CONTRIBUTING.md", "$d/.github/ISSUE_TEMPLATE.md", "$d/.github/MAINTENANCE.md" "$w/.github"
  Copy-Item "$d/doc/design-docs/custom-argument-matching.md", "$d/doc/release-notes/official.md" "$w/doc"
  Copy-Item "$d/mockito-core/src/main/java/org/mockito/Mockito.java", "$d/mockito-core/src/main/java/org/mockito/ArgumentMatchers.java" "$w/src"
}
New-Item -ItemType Directory -Force logs | Out-Null
$agent = 'copilot'
if ($agent -eq 'copilot') {
  $sid = [guid]::NewGuid().ToString()
  $pred = "logs/predictions-$Mode$tag.jsonl"
  Push-Location ../triage-work
  try { $res = copilot -p (Get-Content triage-prompt.txt -Raw) --model claude-haiku-5.5 --max-ai-credits 30 --deny-tool shell --deny-tool write --no-ask-user --session-id $sid --silent 2>$null } finally { Pop-Location }
  # The model may narrate between tool calls; keep only the JSON lines so score.ps1 can parse the file.
  $res = @($res | Where-Object { $_ -match '^\{' })
  [IO.File]::WriteAllText("$PWD/$pred", (($res -join "`n") + "`n"), $utf8)
  $croot = if ($env:COPILOT_HOME) { $env:COPILOT_HOME } else { "$env:USERPROFILE/.copilot" }
  $ev = "$croot/session-state/$sid/events.jsonl"
  (& "$PSScriptRoot/score.ps1" $pred)[1]
  & "$PSScriptRoot/latency.ps1" $ev
  ''
  $rep = & "$PSScriptRoot/report.ps1" copilot $ev
  $idx = [array]::IndexOf($rep, ($rep | Where-Object { $_ -like '| req | calls*' } | Select-Object -First 1))
  $c = ($rep[$idx + 2] -split '[|]') | ForEach-Object { $_.Trim() }
  "Agent's own log: cost $($c[7]), $($c[2]) model calls"
  exit 0
}
