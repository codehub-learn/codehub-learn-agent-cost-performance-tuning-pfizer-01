# Prompt caching for the stable prefix

Goal: see what the cache does to the cost of the stable prefix, by running the same task with caching on and off.

The prefix (system prompt, tools, instruction file) is identical on every call, so the provider can cache it. A cache write costs more than a plain input token; a cache read costs far less (Haiku 5.5 per million tokens: input 0.10, write 0.125, read 0.01).

## Observe the cache

No switch to turn caching off was found (observation only, not verified by the build). Run the same task three times in a row with the `bloated` variant, model `claude-haiku-5-5`, cap 30 AI credits per run (the minimum). The first call writes the cache, later calls read it. The last two columns of `logs/variants.tsv` before the model are `cache_read` and `cache_write`:

```bash
bash scripts/run-variant.sh bloated 3
```

```powershell
pwsh -NoProfile -File scripts/run-variant.ps1 bloated -Runs 3
```

## Prompt for the agent

```
Read logs/variants.tsv. For each run give input tokens, cache read, cache write and cost. How much cheaper is a warm run than the first one, and what would 4,400 warm runs a month cost?
```

## Expected answer

Independent calculation with `jq` from `prices.json` for the warm run (6 new input, about 800 output, 16,084 cache read tokens): 16,084 x 0.01 / 1,000,000 = $0.000161 for the prefix, plus the output, about $0.00056 in total. The same run uncached: 16,090 x 0.10 / 1,000,000 = $0.001609 for the prefix, about $0.0020 in total.

Reference values measured by the author on Haiku 5.5 with another agent's CLI; your Copilot CLI numbers will differ, mostly in prefix size:

| Setting | Run | Cache read | Cache write | Cost |
|---|---|---|---|---|
| Off | 1 to 3 | 0 | 0 | $0.0020 to $0.0022 |
| On | 1 | 5,191 | 10,893 | $0.0018 |
| On | 2, 3 | 16,084 | 0 | $0.0006 to $0.0007 |

A warm run is about 68% cheaper, with the same accuracy (9 of 10). The monthly figures use the measured cost per run: about $0.0021 uncached and about $0.00065 warm, times 4,400 runs, which is about $9.1 and $2.9 a month if every request hits a warm cache. (The formula above, with about 800 output tokens assumed, gives $0.0020 and $0.00056, about $8.8 and $2.5 a month; the small difference is the real output length.)

## Check yourself

- The monthly saving holds only when requests arrive within the 5-minute lifetime; with longer gaps more runs pay the cold cost.
- The 1-hour lifetime is not measured; its writes cost more (0.20 against 0.125 per million on Haiku).
- If cache read and write are not 0 with the variable set, the variable did not reach the agent.
