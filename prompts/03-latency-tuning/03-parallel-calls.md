# Running independent tool calls in parallel

Goal: compare reading five files one at a time with reading them all in one message, and see what that saves.

## Copilot CLI (uses quota, not verified by the build)

Copilot shows a parallel capability flag, but its behaviour was never observed. Run the `seq` and `par` prompts three times each (the docs are copied into `../triage-work/repo-docs`) and count tool calls per message in the report. If it never batches calls, say so; that is the finding. Model `claude-haiku-5-5`, cap 30 AI credits per run (the minimum):

```bash
for i in 1 2 3; do STREAM_TAG=-$i bash scripts/run-stream.sh seq; done
for i in 1 2 3; do STREAM_TAG=-$i bash scripts/run-stream.sh par; done
```

```powershell
foreach ($i in 1..3) { $env:STREAM_TAG = "-$i"; pwsh -NoProfile -File scripts/run-stream.ps1 seq }
foreach ($i in 1..3) { $env:STREAM_TAG = "-$i"; pwsh -NoProfile -File scripts/run-stream.ps1 par }
Remove-Item Env:STREAM_TAG
```

Right after the six runs, get the paths of their events files. Do not rely on "the six newest sessions": your chat with the agent is a session too. This lists the six newest sessions that ran in `triage-work`, newest first (so the three `par` runs, then the three `seq` runs):

```bash
n=0; for f in $(ls -t ~/.copilot/session-state/*/events.jsonl); do head -1 "$f" | grep -q triage-work && { echo "$f"; n=$((n+1)); [ $n -eq 6 ] && break; }; done
```

```powershell
(Get-ChildItem "$HOME/.copilot/session-state/*/events.jsonl" | Sort-Object LastWriteTime -Descending | Where-Object { (Get-Content $_ -TotalCount 1) -like '*triage-work*' } | Select-Object -First 6).FullName
```

## Prompt for the agent

Replace `<six events files>` with the six paths you printed above.

```
Use the latency-report skill on each of these sessions, three par runs and then three seq runs: <six events files>. For each mode give the number of model calls, the most tool calls in one message, the total wait to first token, the wall clock and the cost (read the cost with scripts/report). What did parallel calls save?
```

## Expected answer

Reference values measured by the author on Haiku 5.5 with another agent's CLI; your Copilot CLI numbers will differ, mostly in prefix size:

| Mode | Model calls | Most tool calls in one message | Wait to first token (total) | Wall clock | Cost |
|---|---|---|---|---|---|
| `seq` | 6 | 1 | 5.1 to 5.4 s | 23.0, 24.8, 25.9 s | $0.0041 to $0.0043 |
| `par` | 2 | 5 | 2.7 to 3.0 s | 23.2, 22.0, 25.8 s | $0.0036 to $0.0041 |

Parallel calls cut the model calls from 6 to 2, the waiting by about 2.4 s and the cost by about 7% (fewer calls re-read the prefix). The wall clock is within noise: the reads take milliseconds, so there is little tool time to overlap, and writing the 10 replies (17 to 22 s) dominates.

## Check yourself

- Count model calls from the report, not from the agent's own `turns` field: it said `turns 6` for both modes.
- Parallel calls matter when tools are slow or the call count is high. With fast reads the saving is waiting and cost, not wall clock.
- Wall-clock differences of a few seconds are inside the run-to-run noise (the same prompt took 15 to 26 s); use several runs.
