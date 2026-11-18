#!/usr/bin/env bash
# Run the triage task N times with one instruction variant (and optionally one retrieval mode), score each run and read its
# cost from the agent's own log.
#   scripts/run-variant.sh <none|bloated|trimmed|minimal> [runs=3] [mode]
# mode (retrieval): none = no docs lookup; readme, capped, open = lookup in repo-docs/ (prompts: scripts/lib/triage-prompt-<mode>.txt).
# Without a mode the plain prompt scripts/lib/triage-prompt.txt is used (labels only).
# Each run: clean work folder, copilot -p, $MODEL (default claude-haiku-5-5), 30 AI credits spend cap (the minimum). This uses quota.
# Not verified by the build: the build never starts Copilot CLI. The parts that read a real events file are tested offline.
# Appends one tab-separated line per run to logs/variants.tsv:
#   variant run right accuracy input_tokens(in+cache read+cache write) output_tokens cost_usd call_ms mode tool_calls sourced cache_read cache_write model
set -euo pipefail
cd "$(dirname "$0")/.."
variant="${1:?usage: run-variant.sh none|bloated|trimmed|minimal [runs] [mode]}"; runs="${2:-3}"; mode="${3:-}"
model="${MODEL:-claude-haiku-5.5}"
agent=copilot
cap=30
tools=Read; case "$mode" in capped|open) tools="Read Grep Glob" ;; esac
mkdir -p logs
for i in $(seq 1 "$runs"); do
  extra=()
  # the variant is written as AGENTS.md, which Copilot CLI reads; with no variant nothing custom is loaded
  if [ "$variant" = none ]; then bash scripts/prepare-work.sh >/dev/null; [ "$agent" = copilot ] && extra=(--no-custom-instructions); else bash scripts/prepare-work.sh "eval/variants/$variant.md" >/dev/null; fi
  if [ -n "$mode" ]; then
    cp "scripts/lib/triage-prompt-$mode.txt" ../triage-work/triage-prompt.txt
    case "$mode" in readme|capped|open)
      d=data/mockito; mkdir -p ../triage-work/repo-docs/.github ../triage-work/repo-docs/doc ../triage-work/repo-docs/src
      cp $d/README.md ../triage-work/repo-docs/; cp $d/.github/CONTRIBUTING.md $d/.github/ISSUE_TEMPLATE.md $d/.github/MAINTENANCE.md ../triage-work/repo-docs/.github/
      cp $d/doc/design-docs/custom-argument-matching.md $d/doc/release-notes/official.md ../triage-work/repo-docs/doc/
      cp $d/mockito-core/src/main/java/org/mockito/Mockito.java $d/mockito-core/src/main/java/org/mockito/ArgumentMatchers.java ../triage-work/repo-docs/src/ ;;
    esac
  fi
  sid="$(cat /proc/sys/kernel/random/uuid 2>/dev/null || uuidgen 2>/dev/null || node -e "console.log(crypto.randomUUID())")"
  if [ "$agent" = copilot ]; then
    # Copilot CLI reads files in the work folder without asking; shell and file writes are denied. --no-ask-user keeps the run headless.
    ( cd ../triage-work && copilot -p "$(cat triage-prompt.txt)" --model "$model" --max-ai-credits "$cap" --deny-tool shell --deny-tool write \
        --no-ask-user --session-id "$sid" --silent "${extra[@]}" 2> logs/run.err | { grep '^{' || true; } > logs/predictions.jsonl )
    tfile="${COPILOT_HOME:-$HOME/.copilot}/session-state/$sid/events.jsonl"
    row_agent=copilot
    calls="$(jq -s '[.[] | select(.type=="tool.execution_start")] | length' "$tfile" | tr -d '\r')"
  fi
  right="$(bash scripts/score.sh ../triage-work/logs/predictions.jsonl | sed -n 's/^Accuracy: \([0-9]*\)\/\([0-9]*\) = .*/\1\/\2/p')"
  acc="$(bash scripts/score.sh ../triage-work/logs/predictions.jsonl | sed -n 's/^Accuracy: .* = \(.*\)$/\1/p')"
  row="$(bash scripts/report.sh "$row_agent" "$tfile" | awk -F'|' '/^\| req \| calls/{f=1;next} f&&/^\| 1 /{print; exit}')"
  sourced="$(jq -s '[.[] | select((.source // "null") != "null" and .source != "")] | length' ../triage-work/logs/predictions.jsonl 2>/dev/null | tr -d '\r' || echo 0)"
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$variant" "$i" "$right" "$acc" \
    "$(awk -F'|' '{print $4+$6+$7}' <<<"$row")" "$(awk -F'|' '{print $5+0}' <<<"$row")" \
    "$(awk -F'|' '{gsub(/[ $]/,"",$8); print $8}' <<<"$row")" "$(awk -F'|' '{gsub(/ /,"",$9); print $9}' <<<"$row")" \
    "${mode:--}" "$calls" "${sourced:-0}" "$(awk -F'|' '{print $6+0}' <<<"$row")" "$(awk -F'|' '{print $7+0}' <<<"$row")" "$model" | tee -a logs/variants.tsv
done
