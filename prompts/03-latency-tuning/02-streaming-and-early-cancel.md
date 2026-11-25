# Streaming and early cancellation

Goal: see when the answer becomes visible while it streams, and cancel a run once enough output has arrived.

## Copilot CLI (uses quota, not verified by the build)

What you can do in this topic:

| Goal | How |
|---|---|
| Measure the wait that cancelling cannot save | step 1, `run-stream` |
| See when each answer line appears | step 2, a streamed run with a time on every line |
| Cancel early | step 3, **by hand** with Esc twice |

The course scripts cannot cancel a Copilot CLI run early (`STOP_AFTER` does nothing here), so you do not get a measured figure for the time saved. All steps use model Haiku 5.5 and a cap of 30 AI credits per run (the minimum).

### Step 1: a full run and its waits

`run-stream` runs the whole task and reports the wait to the first token and the generation time of each call, read from the events file:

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

### Step 2: when does each line appear?

Run the same prompt with `--stream on`. The commands put the elapsed time in front of every line as it arrives. Note the time of the first answer line, the third answer line and the last line:

```bash
cd ../triage-work
start=$(date +%s%3N)
copilot -p "$(cat triage-prompt.txt)" --stream on --model claude-haiku-5.5 --max-ai-credits 30 --deny-tool shell --deny-tool write --no-ask-user |
  while IFS= read -r line || [ -n "$line" ]; do printf '%6d ms  %s\n' "$(( $(date +%s%3N) - start ))" "$line"; done
cd -
```

```powershell
Push-Location ../triage-work
$sw = [Diagnostics.Stopwatch]::StartNew()
copilot -p (Get-Content -Raw triage-prompt.txt) --stream on --model claude-haiku-5.5 --max-ai-credits 30 --deny-tool shell --deny-tool write --no-ask-user |
  ForEach-Object { '{0,6} ms  {1}' -f $sw.ElapsedMilliseconds, $_ }
Pop-Location
```

If all lines carry nearly the same time, the output arrived in one block and did not stream line by line. Write that down; it is a finding.

### Step 3: cancel early, by hand

1. Start an interactive session in the work folder:

   ```bash
   cd ../triage-work
   copilot --model claude-haiku-5.5 --max-ai-credits 30 --stream on
   ```

   ```powershell
   Set-Location ../triage-work
   copilot --model claude-haiku-5.5 --max-ai-credits 30 --stream on
   ```

2. Answer **yes** if it asks you to trust the folder.
3. Paste the whole text of `../triage-work/triage-prompt.txt`. Start a stopwatch when you press Enter.
4. When the third answer line is complete, press **Esc twice**. Stop the stopwatch.
5. Write down the stopwatch time, how many answer lines you got, and whether the output really stopped.
6. Type `/exit`, then go back to the course folder with `cd -` (bash) or `Set-Location -` (PowerShell).

Compare your time with the time of the last line in step 2. This is a rough comparison: you stop the clock by hand, the two runs differ in how they start, and run times vary by several seconds.

## Prompt for the agent

Replace `<events.jsonl>` with the path you printed in step 1.

```
Use the latency-report skill on <events.jsonl> (the par run). How long was the wait to the first token of each call, and how much of the wall clock was generation? Why can early cancel not save the wait?
```

## Expected answer

**Reference only.** The author measured these on Haiku 5.5 with another agent's CLI, which can cancel from a script. You cannot reproduce the cancel timings with the steps above, and your Copilot CLI numbers will differ:

- A scripted cancel after 3 lines stopped the run about 1 s after the third line. All emitted labels were right (3 of 3 in each run).
- The third answer line arrived at 17.7, 22.1 and 24.7 s; full runs took 22 to 26 s. The saving is at most about 5 s and sits inside the run-to-run noise.
- The model thinks before it answers: in two captures thinking started at about 2.4 s and the first text arrived at 13.9 and 16.7 s.

What to take from your own runs: whatever you waited before the first answer line is time that no early cancel can save.

## Check yourself

- Early cancel can only save the tail of the answer. It does not shorten the thinking before the first line.
- A lower thinking effort would attack the real delay; it is not measured here.
