# Score predicted issue labels against the maintainers' labels.
# Input: the predictions, slurped (array of {number,label}). Args: $truth (issues.jsonl, slurped), $ids (issue numbers to score).
# Rules: labels are trimmed and lower-cased; a missing or invalid label counts as wrong; a repeated number keeps the last line.
def norm: (. // "") | tostring | gsub("^\\s+|\\s+$"; "") | ascii_downcase;
["bug", "enhancement", "question", "docs"] as $valid
| ($ids | map(tostring)) as $want
| (map(select(type == "object" and has("number"))) | group_by(.number | tostring)
   | map({key: (.[0].number | tostring), value: (last | .label | norm), n: length})) as $preds
| ($preds | map({(.key): .value}) | add // {}) as $byn
| [$truth[] | select(.number | tostring | IN($want[]))
   | (.number | tostring) as $k
   | (($byn[$k]) // null) as $p
   | {number, truth: .label, pred: $p, ok: ($p == .label), valid: ($p != null and ($valid | index($p)) != null)}] as $rows
| ($rows | length) as $total
| ($rows | map(select(.ok)) | length) as $right
| "Scored \($total) issues",
  "Accuracy: \($right)/\($total) = \(if $total == 0 then 0 else ($right * 1000 / $total | round / 10) end)%",
  "",
  "Per label (right/total):",
  ($valid[] as $l | ($rows | map(select(.truth == $l))) as $r
    | "  \($l | (. + "            ")[:12])\($r | map(select(.ok)) | length)/\($r | length)"),
  "",
  "number  truth        predicted      result",
  ($rows | sort_by(.number)[]
    | "\(.number | tostring | (. + "      ")[:6])  \(.truth | (. + "            ")[:12]) \(.pred // "(missing)" | (. + "              ")[:14]) \(if .ok then "ok" elif .pred == null then "MISSING" elif .valid then "wrong" else "INVALID" end)"),
  "",
  "Problems:",
  "  missing:    \($rows | map(select(.pred == null)) | length)",
  "  invalid:    \($rows | map(select(.pred != null and (.valid | not))) | length)",
  "  repeated:   \($preds | map(select(.n > 1)) | length)",
  "  not in set: \($preds | map(select(.key | IN($want[]) | not)) | length)"
