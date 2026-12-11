# Job 5, keep the instructions clean: one decision per subject (a change replaces the old one, saying it
# again adds nothing), and `nsit tidy` finds lines said twice, decisions on the same subject and a CLAUDE.md
# over its length budget. Nothing is changed without the person: tidy only reports.

active() { ls "$PROJECT/.claude/nsit/rules" | wc -l | tr -d ' '; }

t '"use npm" then "we switched to pnpm" leaves one active rule'
new_project plain
nsit add --rule 'Use npm for installs' --why 'the CI image has npm' --who Davit >/dev/null 2>&1
out="$(json_prompt "we switched to pnpm, use it from now on" | hook user-prompt-submit)"
contains "$out" "Already decided on this subject"
contains "$out" "- Use npm for installs [use-npm-for-installs]"
err="$(nsit add --rule 'Use pnpm for installs' --why 'faster, one lockfile' 2>&1 >/dev/null)"
not_ok nsit add --rule 'Use pnpm for installs' --why 'faster, one lockfile'
contains "$err" "A decision on the same subject already exists"
contains "$err" "use-npm-for-installs: Use npm for installs"
contains "$err" "nsit supersede <id>"
ok test "$(active)" = 1
out="$(nsit supersede use-npm-for-installs --rule 'Use pnpm for installs' --why 'faster, one lockfile' --who Davit)"
contains "$out" "use-npm-for-installs is superseded by use-pnpm-for-installs"
ok test "$(active)" = 1
exists "$PROJECT/.claude/nsit/rules/use-pnpm-for-installs.md"
contains "$(cat "$PROJECT/.claude/nsit/archive/use-npm-for-installs.md")" "replaced_by: use-pnpm-for-installs"
contains "$(json_start | hook session-start)" "Use pnpm for installs"
lacks "$(json_start | hook session-start)" "Use npm for installs"

t "saying the same thing again adds nothing"
contains "$(nsit add --rule 'Use pnpm for the installs.' --why 'again')" "already saved as use-pnpm-for-installs"
ok test "$(active)" = 1

t "an unrelated decision, or one marked separate, is added"
ok nsit add --rule 'Never edit generated files in src/gen' --why 'the generator overwrites them'
ok nsit add --rule 'Run yarn only inside the legacy widget folder' --why 'it ships its own lockfile' --separate
ok test "$(active)" = 3

t "the same wording for different folders or commands is not a clash"
ok nsit add --rule 'Keep handlers thin' --why 'logic in services' --scope paths --paths 'src/api/**'
ok nsit add --rule 'Keep handlers thin' --why 'logic in services' --scope paths --paths 'src/jobs/**' --id keep-job-handlers-thin
not_ok nsit add --rule 'Handlers stay thin' --why 'x' --scope paths --paths 'src/api/**'
cleanup_project

t "nsit tidy: a clean project has nothing to tidy"
new_project plain
contains "$(nsit tidy)" "nothing to tidy"
missing "$PROJECT/.claude"

t "nsit tidy finds a planted duplicate in CLAUDE.md, and a line that repeats a decision"
cat > "$PROJECT/CLAUDE.md" <<'DOC'
# Project

- Run the unit tests with `make test` before every push.
- API handlers return typed errors.
- Before every push, run the unit tests with `make test`.

```bash
make test
make test
```

## Style

- Validate request bodies with the shared schema.
DOC
nsit add --rule 'Validate request bodies with the shared schema' --why 'one place for input checks' >/dev/null 2>&1
before="$(cksum < "$PROJECT/CLAUDE.md")"
out="$(nsit tidy)"
contains "$out" 'said twice: CLAUDE.md:3 and CLAUDE.md:5: "Run the unit tests with `make test` before every push."'
contains "$out" "said twice: CLAUDE.md:14 repeats the saved decision validate-request-bodies-with-the-shared-schema"
lacks "$out" "CLAUDE.md:8"
lacks "$out" "CLAUDE.md:4"
ok test "$(printf '%s\n' "$out" | grep -c '^said twice')" = 2
contains "$out" "propose one edit"
ok test "$(cksum < "$PROJECT/CLAUDE.md")" = "$before"

t "the session start says how many things there are to tidy"
contains "$(json_start | hook session-start)" "2 thing(s) to tidy in the instructions"
cleanup_project

t "nsit tidy: two saved decisions on the same subject, and a CLAUDE.md over budget"
new_project plain
nsit add --rule 'Use Jest for unit tests' --why 'existing suites' >/dev/null 2>&1
nsit add --rule 'Write new tests with Vitest' --why 'faster' --separate >/dev/null 2>&1
i=0; : > "$PROJECT/CLAUDE.md"
while [ $i -lt 310 ]; do echo "- Note number $i about module$i and its owner$i." >> "$PROJECT/CLAUDE.md"; i=$((i + 1)); done
out="$(nsit tidy)"
contains "$out" "same subject: "
contains "$out" "use-jest-for-unit-tests"
contains "$out" "write-new-tests-with-vitest"
contains "$out" "too long: CLAUDE.md has 310 lines"
lacks "$out" "said twice"
cleanup_project

t "nsit tidy leaves pairs of ADR entries to the ADRs"
new_project plain
add_bold_adrs 12
nsit scan >/dev/null 2>&1
lacks "$(nsit tidy)" "same subject"
cleanup_project
