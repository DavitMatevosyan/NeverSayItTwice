# Job 6, stop a rule being broken again: a rule's `avoid` pattern counts breaks across sessions; two
# reminders with who and why, then a block. Only the person lifts it (a slash command Claude can't run).

breaks() { cat "$PROJECT/.claude/nsit/state/breaks" 2>/dev/null; }

t "editing src/gen/x.ts: reminded twice, the third attempt is denied with the reason"
new_project plain
nsit add --rule 'Never edit generated clients by hand' --why 'the next generate wipes them' --who Davit \
  --scope paths --paths 'src/gen/**' --avoid 'src/gen/**' --id no-gen-edits >/dev/null 2>&1
export SID=b1
is_empty "$(json_file Read "$PROJECT/src/gen/x.ts" | hook pre-tool-use | grep -F 'this breaks it')"
out="$(json_file Edit "$PROJECT/src/gen/x.ts" | hook pre-tool-use)"
contains "$out" "Never edit generated clients by hand (why: the next generate wipes them; Davit,"
contains "$out" "this breaks it: 1 of 2 before it is blocked"
lacks "$out" '"deny"'
contains "$(json_file Write "$PROJECT/src/gen/y.ts" | hook pre-tool-use)" "this breaks it: 2 of 2"
out="$(json_file Edit "$PROJECT/src/gen/x.ts" | hook pre-tool-use)"
contains "$out" '"permissionDecision":"deny"'
contains "$out" "blocked. This would break a rule the project agreed, already broken 2 times"
contains "$out" "Never edit generated clients by hand (why: the next generate wipes them; Davit,"
contains "$out" "/never-say-it-twice:allow no-gen-edits"
is_empty "$(json_file Edit "$PROJECT/src/other/x.ts" | hook pre-tool-use)"

t "the count survives a new session, and the digest says what is blocked"
export SID=b2
contains "$(json_file Edit "$PROJECT/src/gen/z.ts" | hook pre-tool-use)" '"deny"'
contains "$(json_start | hook session-start)" "Blocked after repeated breaks: no-gen-edits"

t "Claude can't lift the block through nsit or by editing the store"
err="$(nsit supersede no-gen-edits --rule 'Edit generated clients when needed' --why 'x' 2>&1)"
not_ok nsit supersede no-gen-edits --rule 'Edit generated clients when needed' --why 'x'
contains "$err" "Only the person can lift that"
exists "$PROJECT/.claude/nsit/rules/no-gen-edits.md"
not_ok nsit allow no-gen-edits
contains "$(json_file Edit "$PROJECT/.claude/nsit/state/breaks" | hook pre-tool-use)" '"deny"'
contains "$(json_file Write "$PROJECT/.claude/nsit/rules/no-gen-edits.md" | hook pre-tool-use)" '"deny"'
contains "$(json_bash "rm .claude/nsit/state/breaks" | hook pre-tool-use)" '"deny"'
contains "$(json_bash "sed -i s/x/y/ .claude/nsit/rules/no-gen-edits.md" | hook pre-tool-use)" '"deny"'
lacks "$(json_file Read "$PROJECT/.claude/nsit/state/breaks" | hook pre-tool-use)" '"deny"'
contains "$(breaks)" "no-gen-edits 4"

t "the person lifts it with the slash command; reminders start again"
grep -q '^disable-model-invocation: true$' "$PLUGIN/commands/allow.md"; ok test $? = 0
contains "$(json_prompt "/never-say-it-twice:allow no-gen-edits" | hook user-prompt-submit)" "the person lifted the block on rule no-gen-edits"
is_empty "$(breaks)"
contains "$(json_file Edit "$PROJECT/src/gen/x.ts" | hook pre-tool-use)" "this breaks it: 1 of 2"
t "the command's expanded text lifts it too"
json_file Edit "$PROJECT/src/gen/x.ts" | hook pre-tool-use >/dev/null
json_file Edit "$PROJECT/src/gen/x.ts" | hook pre-tool-use >/dev/null
contains "$(printf '%s' "$(cat "$PLUGIN/commands/allow.md")" | sed 's/\$ARGUMENTS/no-gen-edits/g' | sed -n '/^never-say-it-twice-allow/p')" "never-say-it-twice-allow: no-gen-edits"
contains "$(json_prompt "never-say-it-twice-allow: no-gen-edits" | hook user-prompt-submit)" "lifted the block"
contains "$(json_prompt "/never-say-it-twice:allow nothing-here" | hook user-prompt-submit)" "was not blocked"
unset SID
cleanup_project

t "a learned command: npm test is reminded twice, then blocked, also inside a chain"
new_project plain
nsit learn --failed 'npm test' --works 'make test' --why 'no npm test script here' >/dev/null 2>&1
export SID=c1
contains "$(json_bash "npm test" | hook pre-tool-use)" "this breaks it: 1 of 2"
is_empty "$(json_bash "make test" | hook pre-tool-use)"
contains "$(json_bash "cd web && npm test -- --watch" | hook pre-tool-use)" "this breaks it: 2 of 2"
contains "$(json_bash "npm test" | hook pre-tool-use)" '"deny"'
unset SID
cleanup_project

t "a correction asks Claude to make the rule enforceable"
new_project plain
out="$(json_prompt "I told you not to touch src/gen, those files are generated" | hook user-prompt-submit)"
contains "$out" "sounds like a correction"
contains "$out" "--avoid"
lacks "$(json_prompt "add a settings page" | hook user-prompt-submit)" "correction"
ok nsit add --rule 'Keep the changelog in CHANGELOG.md' --why 'release notes' --avoid 'docs/changes/**' --source CLAUDE.md
contains "$(cat "$PROJECT/.claude/nsit/rules/keep-the-changelog-in-changelog-md.md")" "source: CLAUDE.md"
not_ok nsit add --rule 'x y z' --why 'w' --source somewhere
cleanup_project
