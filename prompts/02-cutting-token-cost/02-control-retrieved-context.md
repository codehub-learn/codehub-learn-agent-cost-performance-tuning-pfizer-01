# Controlling retrieved context: passage count, chunk size, relevance cutoff

Goal: measure what letting the agent read project docs costs, and limit it with a real boundary instead of a prompt.

The agent has no retriever; "retrieval" is its own Read, Grep and Glob over a docs copy in `../triage-work/repo-docs` (the README, three `.github` files, a design doc, the 223 KB release notes, the 196 KB `Mockito.java` and the 36 KB `ArgumentMatchers.java`). Run `verify-data` first:

```bash
bash scripts/verify-data.sh
```

```powershell
pwsh -NoProfile -File scripts/verify-data.ps1
```

## Modes

| Mode | Docs allowed |
|---|---|
| `none` | no lookup |
| `readme` | `README.md` only, read once |
| `capped` | at most 2 files, first 60 lines each |
| `open` | any docs, any amount |

## Run (uses quota)

Not verified by the build. `run-variant` copies the docs into `../triage-work/repo-docs` and uses the matching `scripts/lib/triage-prompt-<mode>.txt`. Model `claude-haiku-5-5`, cap 30 AI credits per run (the minimum):

```bash
for m in none readme capped open; do bash scripts/run-variant.sh none 3 $m; done
```

```powershell
foreach ($m in 'none', 'readme', 'capped', 'open') { pwsh -NoProfile -File scripts/run-variant.ps1 none -Runs 3 -Mode $m }
```

## Prompt for the agent

```
Read logs/variants.tsv. For each retrieval mode give the median input tokens, cost per run, tool calls and accuracy. What does an open lookup cost compared with no lookup, and did it improve the labels?
```

## Make the cap real

A prompt that says "at most 2 files" is not a boundary: an agent can still reach for the shell. Use a deny rule. `--deny-tool` beats allow-all (not verified by the build):

```bash
cd ../triage-work && copilot -p "$(cat triage-prompt.txt)" --model claude-haiku-5-5 --max-ai-credits 30 --deny-tool 'shell'; cd -
```

```powershell
Set-Location ../triage-work; copilot -p (Get-Content -Raw triage-prompt.txt) --model claude-haiku-5-5 --max-ai-credits 30 --deny-tool 'shell'; Set-Location ../agent-cost-performance-tuning
```

## Expected answer

Measured by the author (3 runs per mode):

| Mode | Input tokens | Cost per run | Time | Accuracy per run | Tool calls |
|---|---|---|---|---|---|
| `none` | 9.8K | $0.0020 to $0.0024 | 11 to 15 s | 9, 9, 9 | 1 |
| `readme` | 12.3K | $0.0022 to $0.0024 | 12 to 14 s | 9, 8, 8 | 2 |
| `capped` | 40K to 78K | $0.0035 to $0.0055 | 32 to 38 s | 8, 9, 9 | 5 to 6 |
| `open` | 468K to 767K | $0.017 to $0.025 | 25 to 43 s | 9, 9, 9 | 19 to 22 |

An open lookup costs about 10 times no lookup and does not change the labels, because the label needs the issue text, not the docs. Only `open` cites a source on every reply.

## Check yourself

- Input tokens add up every call's input, including cache reads, so many calls inflate them.
- Deduplication and a relevance cutoff are not measured here; `capped` shows passage count and chunk size only.
- Not verified by the build: the Copilot CLI runs and the `--deny-tool` rule inside real sessions.
