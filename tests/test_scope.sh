# Job 3, only where it belongs: a folder rule shows when Claude reads or edits a matching file, a command rule
# before the matching command, a task rule when the prompt is about that task, and each once per session.

new_project plain
nsit add --rule 'Validate every request body with the shared schema' --why 'one place for input checks' \
  --scope paths --paths 'src/api/**' --who Davit >/dev/null 2>&1
nsit add --rule 'Run the full test suite before pushing' --why 'CI is slow to report' \
  --scope moment --moment 'Bash(git push*)' --who Davit >/dev/null 2>&1
nsit add --rule 'Never edit generated clients by hand' --why 'the next generate wipes them' \
  --scope moment --moment 'Edit(src/gen/**)' --who Davit >/dev/null 2>&1
nsit add --rule 'Tag the release only after the changelog is merged' --why 'the tag builds the notes' \
  --scope task --task 'release' --who Davit --id tag-after-changelog >/dev/null 2>&1

t "a folder rule shows for a file in that folder"
export SID=p1
out="$(json_file Edit "$PROJECT/src/api/x.ts" | hook pre-tool-use)"
contains "$out" "Validate every request body"
contains "$out" "rules this project agreed for src/api/x.ts"
contains "$out" "(why: one place for input checks; Davit,"

t "a folder rule does not show for a file elsewhere or for a command"
export SID=p2
is_empty "$(json_file Edit "$PROJECT/web/x.ts" | hook pre-tool-use)"
is_empty "$(json_file Read "$PROJECT/src/apix.ts" | hook pre-tool-use)"
is_empty "$(json_bash "cat src/api/x.ts" | hook pre-tool-use)"

t "a folder rule shows on read too, and only once per session"
export SID=p3
contains "$(json_file Read "$PROJECT/src/api/a/b.ts" | hook pre-tool-use)" "Validate every request body"
is_empty "$(json_file Edit "$PROJECT/src/api/c.ts" | hook pre-tool-use)"
export SID=p4
contains "$(json_file Write "$PROJECT/src/api/c.ts" | hook pre-tool-use)" "Validate every request body"

t "a command rule shows before that command only"
export SID=m1
is_empty "$(json_bash "git status" | hook pre-tool-use)"
is_empty "$(json_bash "git pull" | hook pre-tool-use)"
out="$(json_bash "git push origin main" | hook pre-tool-use)"
contains "$out" "Run the full test suite before pushing"
contains "$out" "rules this project agreed for this command"
lacks "$out" "Validate every request body"

t "a command rule finds the command inside a chain, once per session"
export SID=m2
contains "$(json_bash "cd app && npm test && git push" | hook pre-tool-use)" "Run the full test suite"
is_empty "$(json_bash "git push" | hook pre-tool-use)"

t "an Edit moment covers Write and MultiEdit, not Read or other folders"
export SID=m3
is_empty "$(json_file Read "$PROJECT/src/gen/client.ts" | hook pre-tool-use)"
is_empty "$(json_file Edit "$PROJECT/src/other/client.ts" | hook pre-tool-use)"
contains "$(json_file Write "$PROJECT/src/gen/client.ts" | hook pre-tool-use)" "Never edit generated clients"
export SID=m4
contains "$(json_file MultiEdit "$PROJECT/src/gen/a/b.ts" | hook pre-tool-use)" "Never edit generated clients"

t "a task rule shows only when the prompt mentions the task"
export SID=k1
lacks "$(json_prompt "add a button to the settings page" | hook user-prompt-submit)" "Tag the release"
lacks "$(json_prompt "fix the prerelease banner" | hook user-prompt-submit)" "Tag the release"
out="$(json_prompt "Prepare the Release notes for Friday" | hook user-prompt-submit)"
contains "$out" "decisions this project made for this kind of task"
contains "$out" "Tag the release only after the changelog is merged (why: the tag builds the notes; Davit,"

t "a task rule is not shown twice in one session, and again in the next"
lacks "$(json_prompt "ok, cut the releases now" | hook user-prompt-submit)" "Tag the release"
export SID=k2
contains "$(json_prompt "cut the releases now" | hook user-prompt-submit)" "Tag the release"

t "scoped rules stay out of the session digest, with a count instead"
out="$(json_start | hook session-start)"
lacks "$out" "Validate every request body"
lacks "$out" "Tag the release"
contains "$out" "4 more decision(s) apply only to certain folders, tasks or commands"

t "a retired rule is not shown"
nsit supersede tag-after-changelog --rule 'Tag from CI only' --why 'one path' >/dev/null 2>&1
export SID=k3
out="$(json_prompt "prepare the release" | hook user-prompt-submit)"
lacks "$out" "after the changelog"
contains "$(nsit show tag-after-changelog 2>&1)" "superseded"
cleanup_project

t "key logic shows when Claude opens a file it is anchored to"
new_project plain
nsit logic 'Invoice rounding' --how 'round per line, then sum' --why 'matches the tax office' \
  --anchors 'src/billing' --who Davit >/dev/null 2>&1
export SID=l1
is_empty "$(json_file Read "$PROJECT/src/web/page.ts" | hook pre-tool-use)"
is_empty "$(json_bash "ls src/billing" | hook pre-tool-use)"
out="$(json_file Read "$PROJECT/src/billing/retry.ts" | hook pre-tool-use)"
contains "$out" "key logic for src/billing/retry.ts"
contains "$out" "Invoice rounding: round per line, then sum Why: matches the tax office"
is_empty "$(json_file Edit "$PROJECT/src/billing/retry.ts" | hook pre-tool-use)"
cleanup_project

t "ADR decisions need two of their title words, and a prompt gets at most 3"
new_project plain
mkdir -p "$PROJECT/docs/adr"
for n in 1 2 3 4 5; do
  printf '# %s. Use outbox events for billing part%s\n\nDate: 2026-01-0%s\n\n## Status\n\nAccepted\n\n## Context\n\nLost messages.\n\n## Decision\n\nWrite events to an outbox table.\n' \
    "$n" "$n" "$n" > "$PROJECT/docs/adr/000$n-outbox-$n.md"
done
nsit scan >/dev/null
export SID=a1
lacks "$(json_prompt "the billing page looks off" | hook user-prompt-submit)" "outbox"
out="$(json_prompt "add outbox events to billing" | hook user-prompt-submit)"
contains "$out" "Use outbox events for billing"
ok test "$(printf '%s\n' "$out" | grep -c 'Use outbox events')" = 3
t "the next prompt on the same task gets the rest"
out="$(json_prompt "more outbox events for billing" | hook user-prompt-submit)"
ok test "$(printf '%s\n' "$out" | grep -c 'Use outbox events')" = 2
unset SID
cleanup_project
