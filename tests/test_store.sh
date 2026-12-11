# Remember what was agreed (job 1): nsit add / list / show / digest, in every kind of fresh copy.

for kind in empty plain git monolith; do
  new_project "$kind"

  t "$kind: nothing is written before the first rule"
  out="$(json_start | hook session-start)"
  is_empty "$out"
  missing "$PROJECT/.claude/nsit"

  t "$kind: add saves a rule with its receipt"
  out="$(nsit add --rule 'Use pnpm, not npm' --why 'lockfile is pnpm' --who Davit 2>&1)"
  contains "$out" "saved decision use-pnpm-not-npm"
  f="$PROJECT/.claude/nsit/rules/use-pnpm-not-npm.md"
  exists "$f"
  contains "$(cat "$f")" "why: lockfile is pnpm"
  contains "$(cat "$f")" "who: Davit"
  contains "$(cat "$f")" "when: 20"
  exists "$PROJECT/.claude/nsit/.gitignore"

  t "$kind: saying it again adds nothing; a missing why is refused"
  contains "$(nsit add --rule 'Use pnpm, not npm' --why 'again')" "already saved as use-pnpm-not-npm"
  ok test "$(ls "$PROJECT/.claude/nsit/rules" | wc -l | tr -d ' ')" = 1
  not_ok nsit add --rule 'Something without a reason'

  t "$kind: list, show and digest bring it back"
  contains "$(nsit list)" "Use pnpm, not npm"
  contains "$(nsit show use-pnpm-not-npm)" "rule: Use pnpm, not npm"
  out="$(json_start | hook session-start)"
  contains "$out" "Use pnpm, not npm (why: lockfile is pnpm; Davit"

  t "$kind: a scoped rule is counted, not shown, at session start"
  nsit add --rule 'API handlers return typed errors' --why 'clients switch on code' --scope paths --paths 'src/api/**' >/dev/null 2>&1
  out="$(json_start | hook session-start)"
  lacks "$out" "typed errors"
  contains "$out" "1 more decision(s)"

  cleanup_project
done

t "git: who defaults to git user.name"
new_project git
( cd "$PROJECT" && git config user.name "Git Person" )
nsit add --rule 'Squash nothing' --why 'history is scored' >/dev/null 2>&1
contains "$(nsit show squash-nothing)" "who: Git Person"
cleanup_project

t "nsit run from a subfolder finds the project store"
new_project plain
unset CLAUDE_PROJECT_DIR
nsit add --rule 'Root rule' --why 'test' >/dev/null 2>&1
cd "$PROJECT/src/api" && contains "$(nsit list)" "Root rule"
cleanup_project
