# Cheap-model-first routing: the small model labels all issues with a confidence; issues below the threshold go to the large model.
# Same as route.sh. This uses quota.
# Not verified by the build: the build never starts Copilot CLI.
#   scripts/route.ps1 [-Threshold 0.8]        env: SMALL=claude-haiku-5-5 LARGE=claude-sonnet-5-5
param([double]$Threshold = 0.8)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
$OutputEncoding = [Text.UTF8Encoding]::new($false)
Set-Location (Join-Path $PSScriptRoot '..')
$utf8 = [Text.UTF8Encoding]::new($false); $inv = [Globalization.CultureInfo]::InvariantCulture
$small = if ($env:SMALL) { $env:SMALL } else { 'claude-haiku-5-5' }; $large = if ($env:LARGE) { $env:LARGE } else { 'claude-sonnet-5-5' }
New-Item -ItemType Directory -Force logs | Out-Null
& "$PSScriptRoot/prepare-work.ps1" | Out-Null
Copy-Item scripts/lib/triage-prompt-conf.txt ../triage-work/triage-prompt.txt -Force
# Call <model>: returns an object with result, total_cost_usd and duration_ms
function Call($model) {
  $sid = [guid]::NewGuid().ToString()
  Push-Location ../triage-work
  try { $out = (copilot -p (Get-Content triage-prompt.txt -Raw) --model ($model -replace '-(\d)-(\d)$', '-$1.$2') --max-ai-credits 30 --deny-tool shell --deny-tool write --no-ask-user --session-id $sid --silent 2>$null) -join "`n" } finally { Pop-Location }
  $croot = if ($env:COPILOT_HOME) { $env:COPILOT_HOME } else { "$env:USERPROFILE/.copilot" }
  $rep = & "$PSScriptRoot/report.ps1" copilot "$croot/session-state/$sid/events.jsonl"
  $idx = [array]::IndexOf($rep, ($rep | Where-Object { $_ -like '| req | calls*' } | Select-Object -First 1))
  $c = ($rep[$idx + 2] -split '[|]') | ForEach-Object { $_.Trim() }
  [pscustomobject]@{ result = $out; total_cost_usd = [double]($c[7].TrimStart('$')); duration_ms = [int]$c[8] }
}
function Lines($text) { ($text -split "`r?`n") | Where-Object { $_.Trim() } }
function Money($x) { [string]::Format($inv, '{0:F5}', [double]$x) }
function Acc($file) { [regex]::Match(((& "$PSScriptRoot/score.ps1" $file) -join "`n"), 'Accuracy: (\d+/\d+)').Groups[1].Value }

$r1 = Call $small
[IO.File]::WriteAllText("$PWD/logs/route-small.jsonl", ((Lines $r1.result) -join "`n") + "`n", $utf8)
$c1 = [double]$r1.total_cost_usd; $t1 = [int]$r1.duration_ms
$rows = Lines $r1.result | ForEach-Object { $_ | ConvertFrom-Json }
$truth = @{}; Get-Content eval/issues.jsonl | Where-Object { $_.Trim() } | ForEach-Object { $o = $_ | ConvertFrom-Json; $truth[[int]$o.number] = $o.label }
$esc = @($rows | Where-Object { [double]$_.confidence -lt $Threshold } | ForEach-Object { [int]$_.number })
"Stage 1 ($small): Accuracy: $(Acc logs/route-small.jsonl), cost `$$(Money $c1), $t1 ms"
"Escalated below confidence ${Threshold}: $($esc.Count) issues [$($esc -join ',')]"
foreach ($x in $rows) { "  $($x.number)`t$($truth[[int]$x.number])`t$($x.label)`tconf $($x.confidence)`t$(if ($truth[[int]$x.number] -eq $x.label) { 'ok' } else { 'WRONG' })" }
$c2 = 0.0; $t2 = 0; $large_rows = @()
if ($esc.Count -gt 0) {
  $keep = Get-Content ../triage-work/logs/triage-input.jsonl | Where-Object { $_.Trim() -and ([int](($_ | ConvertFrom-Json).number) -in $esc) }
  [IO.File]::WriteAllText("$((Resolve-Path ../triage-work/logs).Path)/triage-input.jsonl", ($keep -join "`n") + "`n", $utf8)
  $r2 = Call $large
  [IO.File]::WriteAllText("$PWD/logs/route-large.jsonl", ((Lines $r2.result) -join "`n") + "`n", $utf8)
  $c2 = [double]$r2.total_cost_usd; $t2 = [int]$r2.duration_ms
  $large_rows = Lines $r2.result | ForEach-Object { $_ | ConvertFrom-Json }
  "Stage 2 ($large): $($esc.Count) issues, cost `$$(Money $c2), $t2 ms"
} else { [IO.File]::WriteAllText("$PWD/logs/route-large.jsonl", '', $utf8) }
$L = @{}; foreach ($x in $large_rows) { $L[[int]$x.number] = $x.label }
$final = foreach ($x in $rows) { $n = [int]$x.number; $lab = if ($n -in $esc -and $L.ContainsKey($n)) { $L[$n] } else { $x.label }; "{`"number`":$n,`"label`":`"$lab`"}" }
[IO.File]::WriteAllText("$PWD/logs/route-final.jsonl", ($final -join "`n") + "`n", $utf8)
$smallRight = Acc logs/route-small.jsonl; $routedRight = Acc logs/route-final.jsonl
"Routed: $routedRight (small alone $smallRight), total cost `$$(Money ($c1 + $c2)), time $($t1 + $t2) ms"
Add-Content logs/route.tsv ((@($Threshold.ToString($inv), $esc.Count, $smallRight, $routedRight, (Money $c1), (Money $c2), (Money ($c1 + $c2)), $t1, $t2)) -join "`t")
