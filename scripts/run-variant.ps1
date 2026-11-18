# Run the triage task N times with one instruction variant (and optionally one retrieval mode). Same as run-variant.sh. This uses quota.
#   scripts/run-variant.ps1 <none|bloated|trimmed|minimal> [-Runs 3] [-Mode none|readme|capped|open]
# Not verified by the build: the build never starts Copilot CLI. The parts that read a real events file are tested offline.
param([Parameter(Mandatory)][ValidateSet('none', 'bloated', 'trimmed', 'minimal')][string]$Variant, [int]$Runs = 3, [ValidateSet('', 'none', 'readme', 'capped', 'open')][string]$Mode = '')
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
$OutputEncoding = [Text.UTF8Encoding]::new($false)
Set-Location (Join-Path $PSScriptRoot '..')
$model = if ($env:MODEL) { $env:MODEL } else { 'claude-haiku-5.5' }
$agent = 'copilot'
$cap = '30'
$tools = if ($Mode -in 'capped', 'open') { @('Read', 'Grep', 'Glob') } else { @('Read') }
New-Item -ItemType Directory -Force logs | Out-Null
$croot = if ($env:COPILOT_HOME) { $env:COPILOT_HOME } else { "$env:USERPROFILE/.copilot" }
for ($i = 1; $i -le $Runs; $i++) {
  $extra = @()
  # the variant is written as AGENTS.md, which Copilot CLI reads; with no variant nothing custom is loaded
  if ($Variant -eq 'none') { & "$PSScriptRoot/prepare-work.ps1" | Out-Null; if ($agent -eq 'copilot') { $extra = @('--no-custom-instructions') } } else { & "$PSScriptRoot/prepare-work.ps1" -Instructions "eval/variants/$Variant.md" | Out-Null }
  if ($Mode) {
    Copy-Item "scripts/lib/triage-prompt-$Mode.txt" ../triage-work/triage-prompt.txt
    if ($Mode -in 'readme', 'capped', 'open') {
      $d = 'data/mockito'; $w = '../triage-work/repo-docs'
      New-Item -ItemType Directory -Force "$w/.github", "$w/doc", "$w/src" | Out-Null
      Copy-Item "$d/README.md" $w
      Copy-Item "$d/.github/CONTRIBUTING.md", "$d/.github/ISSUE_TEMPLATE.md", "$d/.github/MAINTENANCE.md" "$w/.github"
      Copy-Item "$d/doc/design-docs/custom-argument-matching.md", "$d/doc/release-notes/official.md" "$w/doc"
      Copy-Item "$d/mockito-core/src/main/java/org/mockito/Mockito.java", "$d/mockito-core/src/main/java/org/mockito/ArgumentMatchers.java" "$w/src"
    }
  }
  $sid = [guid]::NewGuid().ToString()
  Push-Location ../triage-work
  if ($agent -eq 'copilot') {
    # Copilot CLI reads files in the work folder without asking; shell and file writes are denied. --no-ask-user keeps the run headless.
    $out = copilot -p (Get-Content triage-prompt.txt -Raw) --model $model --max-ai-credits $cap --deny-tool shell --deny-tool write --no-ask-user --session-id $sid --silent @extra 2>$null
    $file = "$croot/session-state/$sid/events.jsonl"
  }
  [IO.File]::WriteAllText("$PWD/logs/predictions.jsonl", ((@($out | Where-Object { $_ -match '^\{' }) -join "`n") + "`n"), [Text.UTF8Encoding]::new($false))
  Pop-Location
  $score = & "$PSScriptRoot/score.ps1" ../triage-work/logs/predictions.jsonl
  $m = [regex]::Match(($score -join "`n"), 'Accuracy: (\d+/\d+) = (\S+)')
  $rep = & "$PSScriptRoot/report.ps1" $agent $file
  $idx = [array]::IndexOf($rep, ($rep | Where-Object { $_ -like '| req | calls*' } | Select-Object -First 1))
  $c = ($rep[$idx + 2] -split '\|') | ForEach-Object { $_.Trim() }
  if ($agent -eq 'copilot') { $calls = jq -s '[.[] | select(.type=="tool.execution_start")] | length' $file }
  $sourced = jq -s '[.[] | select((.source // "null") != "null" and .source != "")] | length' ../triage-work/logs/predictions.jsonl 2>$null
  if (-not $sourced) { $sourced = 0 }
  $line = @($Variant, $i, $m.Groups[1].Value, $m.Groups[2].Value, ([int]$c[3] + [int]$c[5] + [int]$c[6]), $c[4], $c[7].TrimStart('$'), $c[8], $(if ($Mode) { $Mode } else { "-" }), $calls, $sourced, [int]$c[5], [int]$c[6], $model) -join "`t"
  Add-Content logs/variants.tsv $line; $line
}
