# Scoring the triage task on a small and a large model

Goal: put quality, cost and latency of Haiku 5.5, Sonnet 5.5 and Opus 5.5 side by side on the same task.

The task is the plain labels-only triage of the 10-issue subset (`scripts/lib/triage-prompt.txt`, no instruction file). Quality is label accuracy against the maintainers' labels.

## Copilot CLI (uses quota, not verified by the build)

`run-variant` takes the model from `MODEL`. Cap 30 AI credits per run (the minimum). Copilot's prices equal the model provider's per token, so the ratios hold. Say which model each run uses before it starts:

```bash
for m in claude-haiku-5.5 claude-sonnet-5.5 claude-opus-5.5; do MODEL=$m bash scripts/run-variant.sh none 3; done
```

```powershell
foreach ($m in 'claude-haiku-5.5', 'claude-sonnet-5.5', 'claude-opus-5.5') { $env:MODEL = $m; pwsh -NoProfile -File scripts/run-variant.ps1 none -Runs 3 }
Remove-Item Env:MODEL
```

## Prompt for the agent

```
Read logs/variants.tsv. For each model give the accuracy of each run, the cost of the first (cold) and a later (warm) run, and the call time. At 4,400 warm runs a month, what does each model cost? Is a larger model worth it here?
```

## Expected answer

Measured by the author (3 runs per model):

| Model | Accuracy per run | Cost per run (cold, then warm) | Call time | Monthly (4,400 warm runs) |
|---|---|---|---|---|
| Haiku 5.5 | 8, 9, 8 of 10 | $0.0012, then $0.0004 to $0.0005 | 3.7 to 4.7 s | $1.80 to $2.20 |
| Sonnet 5.5 | 8, 8, 8 | $0.0220, then $0.0035 | 4.3 to 4.4 s | about $15 |
| Opus 5.5 | 8, 8, 8 | $0.0483, then $0.0103 to $0.0104 | 5.2 to 6.0 s | about $46 |

The larger models did not score better. A cold run costs most on the large models because the 9.7K input tokens of the run are written to the cache at $2.50 (Sonnet) or $5.00 (Opus) per million tokens. Independent calculation of the prefix-only write cost (9,708 input tokens, no output, so not a ceiling on a whole run): 9,708 x 2.50 / 1,000,000 = $0.0243 for Sonnet and 9,708 x 5.00 / 1,000,000 = $0.0485 for Opus. The measured cold runs ($0.0220 and $0.0483) are close to it, which shows the cache write is most of a cold run; Sonnet is slightly under because a small part of the prefix was already cached.

## Check yourself

- Compare cost inside the same cache state; the cold run dominates the large models' bill.
- This is a short classification task. A reasoning-heavy task can look different; the result is that a small model wins here, not everywhere.
