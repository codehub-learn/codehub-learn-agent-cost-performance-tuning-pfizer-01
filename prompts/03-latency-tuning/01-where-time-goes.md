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

Re-read the last request of any saved session at no cost (default: the newest). The `latency-report` skill wraps it:

```bash
bash scripts/latency.sh
```

```powershell
pwsh -NoProfile -File scripts/latency.ps1
```

## Prompt for the agent

```
Use the latency-report skill on the newest session (the open run). How many model calls and tool calls were there? What share of the wall clock was waiting for the first token, generating, and waiting for tools? What is the single biggest cost in time?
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
