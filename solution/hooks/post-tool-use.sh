#!/usr/bin/env bash
# PostToolUse (Bash): a command just worked. If a similar one failed earlier in this session, ask Claude to
# keep what it learned, so the next session doesn't hit the same wall.
# Job: 4 learn from what went wrong.
set -u
. "$(dirname "$0")/../lib/common.sh"
input="$(cat)"
session="$(printf '%s' "$input" | json_get session_id)"
id="${session:-none}"; f="$NSIT_SESSION_TMP/${id//[!A-Za-z0-9_-]/_}.failed"   # nsit_fail_file, without a subshell
[ -s "$f" ] || exit 0   # nothing failed in this session: the usual case, and fast
[ "$(printf '%s' "$input" | json_get tool_name)" = Bash ] || exit 0
cmd="$(printf '%s' "$input" | json_get command)"
shape="$(cmd_shape "$cmd" | nsit_redact)"
[ -n "$shape" ] || exit 0

# The latest failure in the last 30 minutes that is like this command: another command for the same job
# ("npm test" then "make test", "pytest" then "python -m pytest"), not the same one tried again and not
# just the same tool doing something else ("git pull" then "git push").
match="$(awk -F "\037" -v now="$(date +%s)" -v ok="$shape" '
  BEGIN {
    split("npm pnpm yarn bun npx pnpx bunx make python python3 py node deno go cargo dotnet bash sh zsh pwsh sudo env run exec git docker uv poetry pipenv gradle mvn java ruby bundle php composer", r, " ")
    for (i in r) RUN[r[i]] = 1
    n = split(ok, w, " "); for (i = 1; i <= n; i++) OK[tolower(w[i])] = 1
  }
  now - $1 <= 1800 && $2 != ok {
    n = split($2, w, " "); like = 0
    for (i = 1; i <= n; i++) { x = tolower(w[i]); if (length(x) >= 3 && x !~ /^-/ && !(x in RUN) && (x in OK)) like = 1 }
    if (like) { best = NR; bad = $2; why = $3 }
  }
  END { if (best) print best "\037" bad "\037" why }
' "$f")"
[ -n "$match" ] || exit 0
IFS="$US" read -r nr bad why <<EOF_M
$match
EOF_M
# Each failure is offered once.
awk -v nr="$nr" 'NR != nr' "$f" > "$f.tmp.$$" 2>/dev/null && mv -f "$f.tmp.$$" "$f" 2>/dev/null
rm -f "$f.tmp.$$" 2>/dev/null
# Already learned? Then the warning before it is in place.
if ls "$NSIT_RULES"/*.md >/dev/null 2>&1 && grep -qxF "avoid: $bad" "$NSIT_RULES"/*.md 2>/dev/null; then exit 0; fi
emit_context PostToolUse "never-say-it-twice: \`$shape\` worked after \`$bad\` failed in this session${why:+ ($why)}. If that is how this project does it, keep it so the next session doesn't hit the same wall: nsit learn --failed '$bad' --works '$shape' --why '<what was wrong with it>'. Tell the person in one line."
exit 0
