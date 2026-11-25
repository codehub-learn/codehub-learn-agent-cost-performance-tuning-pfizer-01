---
name: latency-report
description: Show where the wall-clock time of an agent run goes (wait to first token, generation, tool wait). Use when asked why a run is slow, where the time goes, or what parallel tool calls or early cancel would save.
version: 1.1.0
---

# Latency report

1. Run the task. This uses quota, so say the model and the spend cap first; the script uses `claude-haiku-5-5` and `--max-ai-credits 30`:
   - bash: `bash scripts/run-stream.sh <none|readme|capped|open|seq|par>`
   - PowerShell: `pwsh -NoProfile -File scripts/run-stream.ps1 <mode>`
2. To re-read the last request of a saved session at no cost (default: the newest session):
   - bash: `bash scripts/latency.sh [events.jsonl]`
   - PowerShell: `pwsh -NoProfile -File scripts/latency.ps1 [events.jsonl]`
3. Report the three shares of the wall clock (wait to first token, generation, tool wait), the number of model calls and tool calls, and the most tool calls in one message.
4. Say what the numbers imply: generation usually dominates, and parallel reads save waiting but little wall time when tools are fast. There is no early cancel for a scripted run.

The wait and generation times are measured by Copilot CLI itself; tool wait is the gap between the end of a call and the last tool result of its turn. Single runs vary by several seconds; use several runs before comparing.
