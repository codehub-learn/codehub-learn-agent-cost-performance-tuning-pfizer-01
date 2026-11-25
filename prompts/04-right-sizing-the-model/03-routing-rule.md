# Building a routing rule

Goal: build a cheap-model-first rule with escalation on low confidence, measure it, and decide whether it pays.

The rule: the small model labels every issue and reports a confidence between 0 and 1; issues below a threshold go to the large model, whose label replaces the small one's.

## Copilot CLI (uses quota, not verified by the build)

`scripts/route` runs both stages. Cap 30 AI credits per call; small model `claude-haiku-5.5`, large model `claude-sonnet-5.5` (override with `SMALL` and `LARGE`). Cost and time come from the session's events file:

```bash
bash scripts/route.sh 0        # threshold 0: nothing escalates, shows the confidence per issue
bash scripts/route.sh 0.6
bash scripts/route.sh 0.8
```

```powershell
pwsh -NoProfile -File scripts/route.ps1 -Threshold 0
pwsh -NoProfile -File scripts/route.ps1 -Threshold 0.6
pwsh -NoProfile -File scripts/route.ps1 -Threshold 0.8
```

## Prompt for the agent

```
Read logs/route.tsv. For each threshold give the number of escalated issues, the accuracy of the small model alone and of the routed result, and the total cost. Did routing beat the small model alone? Did the confidence flag the issues the small model got wrong?
```

## Expected answer

Measured by the author (3 runs per threshold, Haiku 5.5 then Sonnet 5.5):

| Rule | Escalated | Accuracy per run | Cost per run | Time |
|---|---|---|---|---|
| Haiku alone | none | 9, 8, 9 of 10 | $0.0005 to $0.0012 | 5.3 to 5.5 s |
| Route below 0.6 | 2 issues (#1243, #3528) | 8, 8, 8 | $0.0024 to $0.0126 | 8.9 to 9.4 s |
| Route below 0.8 | 4 issues | 8, 8, 8 | $0.0031 to $0.0098 | 9.4 to 11.6 s |

Routing gave no accuracy gain and cost about 5 to 10 times Haiku alone once the cache is warm. Confidence is a poor signal here: the issue Haiku always gets wrong (#3503) comes with confidence 0.80 to 0.90, so no threshold catches it, while the issues it is unsure about (#1243, #3528) are mostly right. In two runs routing made the result worse because Sonnet overturned a correct label.

## Check yourself

- A routing rule pays only when difficulty really varies and the large model fixes the hard cases. Here the errors are noisy labels, not model uncertainty.
- Other difficulty signals (body length, a stack trace in the body) were not tested.
- The wide cost spread (for example $0.0024 against $0.0126) is the cold cache on the large model's first call.
