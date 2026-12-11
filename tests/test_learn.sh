# Job 4, learn from what went wrong: a failed command is remembered for the session (shape and one error
# line, redacted, outside the project); when a similar command works, Claude is asked to keep it with
# nsit learn; from then on the failing command gets a warning before it runs.

json_fail() { printf '{"session_id":"%s","hook_event_name":"PostToolUseFailure","tool_name":"Bash","tool_input":{"command":"%s"},"error":"%s"}' "${SID:-s1}" "$1" "$2"; }
json_ok()   { printf '{"session_id":"%s","hook_event_name":"PostToolUse","tool_name":"Bash","tool_input":{"command":"%s"},"tool_response":{"stdout":"ok"}}' "${SID:-s1}" "$1"; }


t "fail npm test, then make test works: Claude is asked to keep it"
unset TMPDIR; new_project plain
export TMPDIR="$T_ROOT/tmp"; mkdir -p "$TMPDIR"
export SID=l1
is_empty "$(json_fail "npm test" "npm error Missing script: \"test\"\nnpm error To see a list of scripts, run:" | hook post-tool-use-failure)"
is_empty "$(json_ok "ls -la" | hook post-tool-use)"
out="$(json_ok "make test" | hook post-tool-use)"
contains "$out" '`make test` worked after `npm test` failed in this session (npm error Missing script:'
contains "$out" "nsit learn --failed 'npm test' --works 'make test'"
missing "$PROJECT/.claude"   # nothing written to the project by the hooks

t "each failure is offered once"
is_empty "$(json_ok "make test" | hook post-tool-use)"

t "nsit learn keeps it, and a fresh session gets the warning before npm test"
out="$(nsit learn --failed 'npm test' --works 'make test' --why 'there is no npm test script; tests run through make' 2>&1)"
contains "$out" "saved decision learn-npm-test"
r="$(cat "$PROJECT/.claude/nsit/rules/learn-npm-test.md")"
contains "$r" 'rule: Run `make test`, not `npm test`'
contains "$r" "moment: Bash(npm test*)"
contains "$r" "avoid: npm test"
export SID=l2
is_empty "$(json_bash "make test" | hook pre-tool-use)"
out="$(json_bash "cd web && npm test -- --watch" | hook pre-tool-use)"
contains "$out" 'Run `make test`, not `npm test` (why: there is no npm test script; tests run through make'
contains "$(nsit learn --failed 'npm test' --works 'make test' --why 'again')" "already learned"

t "once learned, the same wall is not offered again"
export SID=l3
json_fail "npm test" "npm error Missing script" | hook post-tool-use-failure >/dev/null
is_empty "$(json_ok "make test" | hook post-tool-use)"
cleanup_project

t "not offered for the same command tried again, or the same tool doing something else"
unset TMPDIR; new_project plain
export TMPDIR="$T_ROOT/tmp"; mkdir -p "$TMPDIR"
export SID=n1
json_fail "git pull" "fatal: not possible to fast-forward" | hook post-tool-use-failure >/dev/null
is_empty "$(json_ok "git push" | hook post-tool-use)"
json_fail "dotnet test" "error: build failed" | hook post-tool-use-failure >/dev/null
is_empty "$(json_ok "dotnet test" | hook post-tool-use)"
t "pytest then python -m pytest is offered"
json_fail "pytest -q" "bash: pytest: command not found" | hook post-tool-use-failure >/dev/null
contains "$(json_ok "python -m pytest -q" | hook post-tool-use)" '`python -m pytest -q` worked after `pytest -q` failed'
t "another session does not see this session's failures"
json_fail "npm run build" "npm error Missing script: build" | hook post-tool-use-failure >/dev/null
export SID=n2
is_empty "$(json_ok "make build" | hook post-tool-use)"
cleanup_project

t "no secret and no raw output is kept"
unset TMPDIR; new_project plain
export TMPDIR="$T_ROOT/tmp"; mkdir -p "$TMPDIR"
export SID=x1
gh="$(fake_secret github)"
json_fail "TOKEN=$gh curl -H x https://example.invalid/api" "error: 401 for token $gh\nline two of the output\nline three" | hook post-tool-use-failure >/dev/null
odd="$(printf 'zq81%.0s' 1 2 3 4 5 6 7 8 9 10)"   # a long token of no known secret shape
json_fail "make deploy" "error: credential $odd rejected" | hook post-tool-use-failure >/dev/null
kept="$(cat "$TMPDIR"/never-say-it-twice-*/*.failed)"
lacks "$kept" "$gh"
lacks "$kept" "$odd"
contains "$kept" "error: credential"
contains "$kept" "rejected"
lacks "$kept" "line two"
contains "$kept" "curl -H x https://example.invalid/api"
missing "$PROJECT/.claude"
t "learn refuses a missing why, and its rule goes through redaction"
not_ok nsit learn --failed 'npm test' --works 'make test'
nsit learn --failed "deploy --key $gh" --works 'make deploy' --why 'keys come from the vault' >/dev/null 2>&1
lacks "$(cat "$PROJECT"/.claude/nsit/rules/*.md)" "$gh"
unset SID
cleanup_project
unset TMPDIR
