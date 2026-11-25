#!/usr/bin/env bash
# Cheap-model-first routing: the small model labels all issues with a confidence; issues below the threshold go to the large model.
#   scripts/route.sh [threshold=0.8]        env: SMALL=claude-haiku-5-5 LARGE=claude-sonnet-5-5
# Spend cap 30 AI credits (the minimum) per model call, shell and file writes denied. Costs and times come from the agent's own events file. This uses quota.
# Not verified by the build: the build never starts Copilot CLI.
# Writes logs/route-small.jsonl, logs/route-large.jsonl, logs/route-final.jsonl and appends one line to logs/route.tsv:
#   threshold escalated small_right routed_right small_cost large_cost total_cost small_ms large_ms
set -euo pipefail
cd "$(dirname "$0")/.."
thr="${1:-0.8}"; small="${SMALL:-claude-haiku-5-5}"; large="${LARGE:-claude-sonnet-5-5}"
mkdir -p logs
bash scripts/prepare-work.sh >/dev/null
cp scripts/lib/triage-prompt-conf.txt ../triage-work/triage-prompt.txt
# call <model>: prints one JSON object with result, total_cost_usd and duration_ms
call_copilot() {
  local sid out row cost ms
  sid="$(cat /proc/sys/kernel/random/uuid 2>/dev/null || uuidgen 2>/dev/null || node -e "console.log(crypto.randomUUID())")"
  out="$( cd ../triage-work && copilot -p "$(cat triage-prompt.txt)" --model "$(sed 's/-\([0-9]\)-\([0-9]\)$/-\1.\2/' <<<"$1")" --max-ai-credits 30 --deny-tool shell --deny-tool write --no-ask-user --session-id "$sid" --silent 2>/dev/null )"
  row="$(bash scripts/report.sh copilot "${COPILOT_HOME:-$HOME/.copilot}/session-state/$sid/events.jsonl" | awk -F'|' '/^[|] req [|] calls/{f=1;next} f&&/^[|] 1 /{print; exit}')"
  cost="$(awk -F'|' '{gsub(/[ $]/,"",$8); print $8+0}' <<<"$row")"; ms="$(awk -F'|' '{gsub(/ /,"",$9); print $9+0}' <<<"$row")"
  jq -n --arg r "$out" --argjson c "$cost" --argjson t "$ms" '{result: $r, total_cost_usd: $c, duration_ms: $t}'
}
call() { call_copilot "$1"; }
r1="$(call "$small")"
echo "$r1" | jq -r '.result' | tr -d '\r' > logs/route-small.jsonl
c1="$(printf '%.5f' "$(echo "$r1" | jq -r '.total_cost_usd')")"; t1="$(echo "$r1" | jq -r '.duration_ms')"
esc="$(jq -c --argjson t "$thr" 'select((.confidence // 0) < $t) | .number' logs/route-small.jsonl | jq -s -c .)"
n="$(echo "$esc" | jq 'length')"
echo "Stage 1 ($small): $(bash scripts/score.sh logs/route-small.jsonl | sed -n 2p), cost \$$c1, $t1 ms"
echo "Escalated below confidence $thr: $n issues $esc"
jq -c -n --slurpfile t eval/issues.jsonl --slurpfile p logs/route-small.jsonl '$p[] | . as $x | {number, label, confidence, truth: ($t[] | select(.number == $x.number) | .label)}' \
  | jq -r '"  \(.number)\t\(.truth)\t\(.label)\tconf \(.confidence)\t\(if .truth == .label then "ok" else "WRONG" end)"' | tr -d '\r'
c2=0.00000; t2=0; : > logs/route-large.jsonl
if [ "$n" -gt 0 ]; then
  jq -c --argjson e "$esc" 'select(.number | IN($e[]))' ../triage-work/logs/triage-input.jsonl > ../triage-work/logs/triage-input.tmp && mv ../triage-work/logs/triage-input.tmp ../triage-work/logs/triage-input.jsonl
  r2="$(call "$large")"
  echo "$r2" | jq -r '.result' | tr -d '\r' > logs/route-large.jsonl
  c2="$(printf '%.5f' "$(echo "$r2" | jq -r '.total_cost_usd')")"; t2="$(echo "$r2" | jq -r '.duration_ms')"
  echo "Stage 2 ($large): $n issues, cost \$$c2, $t2 ms"
fi
jq -n -c --slurpfile s logs/route-small.jsonl --slurpfile l logs/route-large.jsonl --argjson e "$esc" '($l | map({(.number | tostring): .label}) | add // {}) as $L | $s[] | {number, label: (if (.number | IN($e[])) then ($L[.number | tostring] // .label) else .label end)}' | tr -d '\r' > logs/route-final.jsonl
small_right="$(bash scripts/score.sh logs/route-small.jsonl | sed -n 's/^Accuracy: \([0-9]*\/[0-9]*\) .*/\1/p')"
routed_right="$(bash scripts/score.sh logs/route-final.jsonl | sed -n 's/^Accuracy: \([0-9]*\/[0-9]*\) .*/\1/p')"
total="$(printf '%.5f' "$(jq -n "$c1 + $c2")")"
echo "Routed: $routed_right (small alone $small_right), total cost \$$total, time $((t1 + t2)) ms"
printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$thr" "$n" "$small_right" "$routed_right" "$c1" "$c2" "$total" "$t1" "$t2" | tee -a logs/route.tsv >/dev/null
