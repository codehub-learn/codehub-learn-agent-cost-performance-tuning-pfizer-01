#!/usr/bin/env bash
# Where the wall-clock time goes in one run: time to first token, generation time, tool round trips per model call.
# Reads the events file of a Copilot CLI session (the last request in it). Starts no agent.
#   scripts/latency.sh [events.jsonl]       default: the newest session
set -euo pipefail
cd "$(dirname "$0")/.."
agent=copilot
if [ "$agent" = copilot ]; then
  f="${1:-}"
  [ -n "$f" ] || f="$(ls -t "${COPILOT_HOME:-$HOME/.copilot}"/session-state/*/events.jsonl | head -1)"
  jq -s -r -f scripts/lib/latency-copilot.jq "$f" | tr -d '\r'
  exit 0
fi
