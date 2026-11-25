# Streaming and early cancellation

Goal: see when the answer becomes visible while it streams, and cancel a run once enough output has arrived.

## Copilot CLI (uses quota, not verified by the build)

`--stream on` streams the answer, and Esc twice cancels an interactive run. A scripted run cannot be cancelled early, so `run-stream` runs the whole task and reports the wait to the first token and the generation time of each call, read from the events file. Model `claude-haiku-5-5`, cap 30 AI credits per run (the minimum):

```bash
bash scripts/run-stream.sh par
```

```powershell
pwsh -NoProfile -File scripts/run-stream.ps1 par
```

Right after that run, get the path of its events file. Do not rely on "the newest session": once you chat with the agent, the newest session is that chat, not the run. This picks the newest session that ran in `triage-work`:

```bash
for f in $(ls -t ~/.copilot/session-state/*/events.jsonl); do head -1 "$f" | grep -q triage-work && { echo "$f"; break; }; done
```

```powershell
(Get-ChildItem "$HOME/.copilot/session-state/*/events.jsonl" | Sort-Object LastWriteTime -Descending | Where-Object { (Get-Content $_ -TotalCount 1) -like '*triage-work*' } | Select-Object -First 1).FullName
```

To see the streaming yourself, run the same prompt with `--stream on` in a terminal and time the first line:

```bash
cd ../triage-work && time copilot -p "$(cat triage-prompt.txt)" --stream on --model claude-haiku-5.5 --max-ai-credits 30; cd -
```

```powershell
Set-Location ../triage-work; Measure-Command { copilot -p (Get-Content -Raw triage-prompt.txt) --stream on --model claude-haiku-5.5 --max-ai-credits 30 | Out-Host }; Set-Location ../agent-cost-performance-tuning
```

## Prompt for the agent

Replace `<events.jsonl>` with the path you printed above.

```
Use the latency-report skill on <events.jsonl> (the par run). How long was the wait to the first token of each call, and how much of the wall clock was generation? Why can early cancel not save the wait?
```

## Expected answer

Reference values measured by the author on Haiku 5.5 with another agent's CLI; your Copilot CLI numbers will differ, mostly in prefix size:

- Cancelling after 3 lines works: the run stops about 1 s after the third line, and no agent process is left. All emitted labels were right (3 of 3 in each run).
- The third answer line arrived at 17.7, 22.1 and 24.7 s; full runs took 22 to 26 s. The saving is at most about 5 s and sits inside the run-to-run noise.
- The model thinks before it answers: in two captures thinking started at about 2.4 s and the first text arrived at 13.9 and 16.7 s. Streaming shows output after about 2.5 s, but that is thinking; the first complete answer line comes at 14 to 23 s.

## Check yourself

- Early cancel can only save the tail of the answer. It does not shorten the thinking before the first line.
- A lower thinking effort would attack the real delay; it is not measured here.
