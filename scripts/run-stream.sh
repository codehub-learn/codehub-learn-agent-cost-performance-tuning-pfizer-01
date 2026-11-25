#!/usr/bin/env bash
# One triage run with copilot -p, then the latency report read from the session's events file. This uses quota.
#   scripts/run-stream.sh <none|readme|capped|open|seq|par> [extra copilot flags...]
# Model claude-haiku-5-5, spend cap 30 AI credits, clean work folder. Writes logs/predictions-<mode><tag>.jsonl.
# Environment: STREAM_TAG=-1 adds a suffix to the file names. There is no early cancel: Copilot CLI cannot be stopped from a script.
# Not verified by the build: the build never starts Copilot CLI.
set -euo pipefail
cd "$(dirname "$0")/.."
mode="${1:?usage: run-stream.sh none|readme|capped|open|seq|par [extra flags]}"; shift || true
tag="${STREAM_TAG:-}"; cap_after="${STOP_AFTER:-}"
cap_tools=Read; case "$mode" in capped|open) cap_tools="Read Grep Glob" ;; esac
bash scripts/prepare-work.sh >/dev/null
cp "scripts/lib/triage-prompt-$mode.txt" ../triage-work/triage-prompt.txt
case "$mode" in readme|capped|open|seq|par)
  d=data/mockito; w=../triage-work/repo-docs; mkdir -p $w/.github $w/doc $w/src
  cp $d/README.md $w/; cp $d/.github/CONTRIBUTING.md $d/.github/ISSUE_TEMPLATE.md $d/.github/MAINTENANCE.md $w/.github/
  cp $d/doc/design-docs/custom-argument-matching.md $d/doc/release-notes/official.md $w/doc/
  cp $d/mockito-core/src/main/java/org/mockito/Mockito.java $d/mockito-core/src/main/java/org/mockito/ArgumentMatchers.java $w/src/ ;;
esac
mkdir -p logs
agent=copilot
if [ "$agent" = copilot ]; then
  sid="$(cat /proc/sys/kernel/random/uuid 2>/dev/null || uuidgen 2>/dev/null || node -e "console.log(crypto.randomUUID())")"
  pred="logs/predictions-$mode$tag.jsonl"
  # The model may narrate between tool calls; keep only the JSON lines so score.sh can parse the file.
  ( cd ../triage-work && copilot -p "$(cat triage-prompt.txt)" --model claude-haiku-5.5 --max-ai-credits 30 --deny-tool shell --deny-tool write --no-ask-user --session-id "$sid" --silent "$@" 2>/dev/null ) | tr -d '\r' | { grep '^{' || true; } > "$pred"
  events="${COPILOT_HOME:-$HOME/.copilot}/session-state/$sid/events.jsonl"
  bash scripts/score.sh "$pred" | sed -n 2p
  bash scripts/latency.sh "$events"
  echo
  bash scripts/report.sh copilot "$events" | awk -F'|' '/^[|] req [|] calls/{f=1;next} f&&/^[|] 1 /{gsub(/[ $]/,"",$8); print "Agent'"'"'s own log: cost $" $8 ", " $3+0 " model calls"; exit}'
  exit 0
fi
