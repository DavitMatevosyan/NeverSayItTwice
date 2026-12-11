#!/usr/bin/env bash
# PostToolUseFailure (Bash): remember for this session that a command failed: its shape and one error line,
# redacted, never the raw output. PostToolUse uses it when a similar command then works.
# Job: 4 learn from what went wrong.
set -u
. "$(dirname "$0")/../lib/common.sh"
input="$(cat)"
[ "$(printf '%s' "$input" | json_get tool_name)" = Bash ] || exit 0
cmd="$(printf '%s' "$input" | json_get command)"
[ -n "$cmd" ] || exit 0
session="$(printf '%s' "$input" | json_get session_id)"
err="$(printf '%s' "$input" | json_get error)"
shape="$(cmd_shape "$cmd" | nsit_redact)"
[ -n "$shape" ] || exit 0
# One error line: the first that says what went wrong, else the first one; no long tokens (they may be values).
line="$(printf '%s\n' "$err" | nsit_redact | awk '
  { gsub(/\037/, " "); gsub(/[ \t]+/, " "); sub(/^ /, "") }
  $0 != "" && first == "" { first = $0 }
  tolower($0) ~ /(error|not found|unknown|missing|cannot|can.t|failed|no such|denied|invalid|not recognized)/ { pick = $0; exit }
  END {
    t = (pick != "") ? pick : first; n = split(t, w, " "); out = ""
    for (i = 1; i <= n; i++) if (length(w[i]) <= 30) out = out (out != "" ? " " : "") w[i]
    print substr(out, 1, 160)
  }')"
f="$(nsit_fail_file "$session")"
mkdir -p "$NSIT_SESSION_TMP" 2>/dev/null && chmod 700 "$NSIT_SESSION_TMP" 2>/dev/null
find "$NSIT_SESSION_TMP" -name '*.failed' -mtime +1 -exec rm -f {} + 2>/dev/null
{ [ -f "$f" ] && tail -n 9 "$f"; printf '%s\037%s\037%s\n' "$(date +%s)" "$shape" "$line"; } > "$f.tmp.$$" 2>/dev/null \
  && mv -f "$f.tmp.$$" "$f" 2>/dev/null
rm -f "$f.tmp.$$" 2>/dev/null
exit 0
