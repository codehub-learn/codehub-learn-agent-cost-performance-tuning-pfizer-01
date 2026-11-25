# Measuring where wall-clock time goes

Goal: split the wall-clock time of one run into waiting for the first token, generating, and waiting for tools.

## Copilot CLI (uses quota, not verified by the build)

`run-stream` runs the triage once with `copilot -p` and prints the split, read from the session's events file (Copilot CLI logs `timeToFirstTokenMs` and the call `duration` on every call). Model `claude-haiku-5.5`, cap 30 AI credits per run (the minimum):

```bash
bash scripts/run-stream.sh none
bash scripts/run-stream.sh open
```

```powershell
pwsh -NoProfile -File scripts/run-stream.ps1 none
pwsh -NoProfile -File scripts/run-stream.ps1 open
```

Right after the `open` run, get the path of its events file. Do not rely on "the newest session": once you chat with the agent, the newest session is that chat, not the run. This picks the newest session that ran in `triage-work`:

```bash
for f in $(ls -t ~/.copilot/session-state/*/events.jsonl); do head -1 "$f" | grep -q triage-work && { echo "$f"; break; }; done
```

```powershell
(Get-ChildItem "$HOME/.copilot/session-state/*/events.jsonl" | Sort-Object LastWriteTime -Descending | Where-Object { (Get-Content $_ -TotalCount 1) -like '*triage-work*' } | Select-Object -First 1).FullName
```

Re-read the last request of that session at no cost (the `latency-report` skill wraps it):

```bash
bash scripts/latency.sh <events.jsonl>
```

```powershell
pwsh -NoProfile -File scripts/latency.ps1 <events.jsonl>
```

## Prompt for the agent

Replace `<events.jsonl>` with the path you printed above.

```
Use the latency-report skill on <events.jsonl> (the open run). How many model calls and tool calls were there? What share of the wall clock was waiting for the first token, generating, and waiting for tools? What is the single biggest cost in time?
```

## Expected answer

Reference values measured by the author on Haiku 5.5 with another agent's CLI; your Copilot CLI numbers will differ, mostly in prefix size:

| Run | Wall clock | Wait to first token | Generation | Tool wait | Tool calls |
|---|---|---|---|---|---|
| `none` | 14 to 18 s | 25 to 34% | 66 to 74% | about 1% | 1 |
| `open` | 83 s | 18% | 79% | 2% | 18 in 11 calls |

Generation dominates: most of the wall clock is the model writing, and tool wait is small.

## Check yourself

- The columns must add up: wait + generate + tool wait + "other" equals the wall clock, with "other" near zero (32 to 66 ms in the runs). A large or negative "other" means the attribution is wrong.
- The times are measured from outside the agent, so they include the trip to the API.
- Single runs vary by several seconds (the same `none` run took 14 to 18 s). Use several runs before comparing.
