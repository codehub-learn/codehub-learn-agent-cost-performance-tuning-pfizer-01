# Where the wall-clock time goes in the LAST request of a Copilot CLI session, from its events.jsonl (slurped).
# A request runs from the last user.message to the last assistant.turn_end after it. Per model call (one usage_record per turn):
#   wait   = time to first token, measured by Copilot (timeToFirstTokenMs)
#   gen    = call duration minus wait
#   tool   = time from the end of the call until its last tool result arrived (0 without tools)
#   tools  = tool calls issued in that turn (more than 1 means parallel calls)
# Wall clock comes from the event timestamps, so it includes everything the agent did between calls ("other").
def ms: (.[0:19] + "Z" | fromdateiso8601) * 1000 + (.[20:23] | tonumber);
def pad($n): tostring | (. + "          ")[:$n];
(map(select(.type == "user.message")) | last | .timestamp | ms) as $t0
| map(select((.timestamp | ms) >= $t0)) as $r
| ($r | map(select(.type == "assistant.turn_end")) | last | .timestamp | ms) as $t1
| ($r | map(select(.type == "assistant.turn_start")) | map(.data.turnId)) as $turns
| ($r | map(select(.type == "session.usage_record" and .data.usage != null))) as $u
| ($r | map(select(.type == "tool.execution_start"))) as $ts
| ($r | map(select(.type == "tool.execution_complete"))) as $tc
| [range(0; $u | length)
   | . as $i | $u[$i] as $x | ($turns[$i] // null) as $turn
   | ($x.data.usage.timeToFirstTokenMs // 0 | round) as $w
   | ($x.data.usage.duration // 0) as $d
   | ($ts | map(select(.data.turnId == $turn)) | length) as $n
   | ($tc | map(select(.data.turnId == $turn) | .timestamp | ms) | max) as $done
   | {wait: $w, gen: ($d - $w), tool: (if $n > 0 and $done != null then ([$done - ($x.timestamp | ms), 0] | max) else 0 end), tools: $n}] as $c
| ($t1 - $t0) as $wall
| ($c | map(.wait) | add // 0) as $w | ($c | map(.gen) | add // 0) as $g | ($c | map(.tool) | add // 0) as $tl
| ($c | map(.tools) | add // 0) as $nt | ($c | map(.tools) | max // 0) as $mx
| "Model calls: \($c | length), tool calls: \($nt) (most in one message: \($mx)), wall clock: \($wall) ms",
  "",
  "call  wait_to_first_token_ms  generate_ms  tool_wait_ms  tools",
  ($c | to_entries[] | "\((.key + 1) | pad(4))  \(.value.wait | pad(22))  \(.value.gen | pad(11))  \(.value.tool | pad(12))  \(.value.tools)"),
  "",
  "Totals: wait \($w) ms, generate \($g) ms, tool wait \($tl) ms, other \($wall - $w - $g - $tl) ms",
  "Share of wall clock: wait \(if $wall > 0 then ($w * 100 / $wall | round) else 0 end)%, generate \(if $wall > 0 then ($g * 100 / $wall | round) else 0 end)%, tool wait \(if $wall > 0 then ($tl * 100 / $wall | round) else 0 end)%"
