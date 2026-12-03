# Offline IAM evaluator shared by tests/batch_iam_offline.sh (P6) and
# tests/drift_iam_offline.sh (P8). Input: {policies: {name: [statements]}}.
# Args: --argjson roles {matrix role: policy name}, --slurpfile m <matrix>.
# Output: one line per case, "ok" or "WRONG", then role, expect, action, resource, context.
# Rules: IAM globs (* and ? match any character, "/" included; actions ignore
# case); a statement applies only when every condition holds for the case
# context; a missing key fails a condition except IfExists and ForAllValues.
  def rx: gsub("(?<c>[.+^$(){}\\[\\]|\\\\])"; "\\\(.c)") | gsub("\\*"; ".*") | gsub("\\?"; ".");
  def glob($v): . as $g | $v | test("^" + ($g | rx) + "$");
  def iglob($v): . as $g | $v | ascii_downcase | test("^" + ($g | ascii_downcase | rx) + "$");
  def list: if type == "array" then . else [.] end;
  def cond_ok($ctx):
    to_entries | all(.key as $op | .value | to_entries | all(
      .key as $k | (.value | list) as $want | ($ctx[$k]) as $have |
      if $op == "StringEquals" then $have != null and ([$have | list[] | . as $h | $want | index($h)] | all(. != null))
      elif $op == "StringLike" then $have != null and ([$have | list[] | . as $h | any($want[]; glob($h))] | all)
      elif $op == "StringEqualsIfExists" then $have == null or ([$have | list[] | . as $h | $want | index($h)] | all(. != null))
      elif $op == "ForAllValues:StringEquals" then $have == null or ([$have | list[] | . as $h | $want | index($h)] | all(. != null))
      elif $op == "Bool" then $have != null and (($have | tostring) == ($want[0] | tostring))
      else error("unsupported operator " + $op) end));
  ($m[0].cases) as $cases
  | . as $p
  | $cases[]
  | . as $c
  | ($p.policies[$roles[$c.role]] // error("no policy for role " + $c.role)) as $st
  | (if any($st[]; .Effect == "Allow"
        and any((.Action | list)[]; iglob($c.action))
        and any((.Resource | list)[]; glob($c.resource))
        and ((.Condition // {}) | cond_ok($c.context // {}))) then "allowed" else "implicitDeny" end) as $got
  | "\(if $got == $c.expect then "ok   " else "WRONG" end)\t\($c.role)\t\($c.expect)\t\($c.action)\t\($c.resource)\t\($c.context // {} | tostring)"

