# Label accuracy of an agent's triage output against the maintainers' labels (eval/issues.jsonl). No agent is started.
#   scripts/score.ps1 predictions.jsonl [-All]
# predictions.jsonl: one JSON object per line, for example {"number":1514,"label":"bug"}; labels: bug, enhancement, question, docs.
# Scores the 10-issue subset in eval/subset10.txt; pass -All to score all 30 issues.
param([Parameter(Mandatory)][string]$Predictions, [switch]$All)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
$OutputEncoding = [Text.UTF8Encoding]::new($false)
Set-Location (Join-Path $PSScriptRoot '..')
$ids = if ($All) { (jq -s -c 'map(.number)' eval/issues.jsonl) } else { (jq -s -c . eval/subset10.txt) }
jq -s -r --slurpfile truth eval/issues.jsonl --argjson ids $ids -f scripts/lib/score.jq $Predictions
