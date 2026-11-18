# Trimming the system prompt and few-shot examples against a quality baseline

Goal: cut instruction text and examples and prove, with a score, that quality did not drop.

Quality is label accuracy against the maintainers' labels on a fixed 10-issue subset (`eval/subset10.txt`), scored by `scripts/score`. Cost and prefix size come from the agent's own log.

## Variants

`eval/variants/` holds three instruction files; `none` means no file.

| Variant | Size | Content |
|---|---|---|
| `bloated` | 9.1 KB | long guidelines, label definitions, 12 worked examples |
| `trimmed` | 0.7 KB | four-line rules, 4 title-only examples |
| `minimal` | 0.2 KB | the label list and output format |

## Run (uses quota)

Not verified by the build. `run-variant` writes the variant as `AGENTS.md` in `../triage-work`, which Copilot CLI reads; the run without a variant loads no custom instructions. Model `claude-haiku-5-5`, cap 30 AI credits per run (the minimum). Copilot CLI has no bare mode, so its prefix is larger than in the numbers below; record it:

```bash
for v in bloated trimmed minimal none; do bash scripts/run-variant.sh $v 3; done
```

```powershell
foreach ($v in 'bloated', 'trimmed', 'minimal', 'none') { pwsh -NoProfile -File scripts/run-variant.ps1 $v -Runs 3 }
```

Each line of `logs/variants.tsv` is one run: variant, run, right, accuracy, input tokens, output tokens, cost, call ms, and more.

## Prompt for the agent

```
Read logs/variants.tsv. For each variant, give the median accuracy, the input tokens (both calls) and the cost of the first run (cold cache) and of a later run (warm cache). Which variant would you keep, and why?
```

## Expected answer

Reference values measured by the author on Haiku 5.5 with another agent's CLI; your Copilot CLI numbers will differ, mostly in prefix size:

| Variant | Input tokens (both calls) | Accuracy per run | Cost per run (cold, then warm) |
|---|---|---|---|
| `none` | 9.7K | 9, 9, 8 of 10 | $0.0011, then $0.0005 |
| `bloated` | 16.1K | 9, 9, 9 | $0.0019, then $0.0006 |
| `trimmed` | 10.2K | 9, 9, 8 | $0.0013, then $0.0004 |
| `minimal` | 9.8K | 9, 9, 9 | $0.0011, then $0.0004 |

The median accuracy is 9 of 10 for every variant: the 12 examples add 6.4K input tokens over the two calls (+65%) and no accuracy. Keep `trimmed` or `minimal`.

## Check yourself

- The input token counts add up both calls of a run (the second call also carries the issue file) and repeat run to run; costs depend on cache state, so compare tokens, or cost inside the same cache state.
- One issue of difference (an 8 against a 9) is noise: the unstable `question` issues flip between runs. Do not conclude from one run.
- The expected values are the author's measurements; yours may differ by a token or a cent but not in shape.
