# Job 2a, end a rule when its condition is met: date, merged branch, tag, file exists, file missing.
# Session start retires met rules into the archive and says so in one line; an unknown condition (no git)
# keeps the rule without an error.

g() { git -c user.name=Tester -c user.email=tester@example.invalid "$@"; }
rule_file() { printf '%s' "$PROJECT/.claude/nsit/$1/$2.md"; }
start() { json_start | hook session-start; }

t "nsit add refuses an end condition it can't check"
new_project plain
not_ok nsit add --rule 'x' --why 'y' --expires-when 'when the redesign ships'
not_ok nsit add --rule 'x' --why 'y' --expires-when 'date:next week'
not_ok nsit add --rule 'x' --why 'y' --expires-when 'merged:'
ok nsit add --rule 'Keep the old checkout' --why 'y' --expires-when 'merged:feature/redesign'
contains "$(cat "$(rule_file rules keep-the-old-checkout)")" "expires_when: merged:feature/redesign"

t "nsit check with nothing met says so"
contains "$(nsit check)" "nothing to retire"
exists "$(rule_file rules keep-the-old-checkout)"
cleanup_project

t "date: a past date or today retires, a future date keeps"
new_project plain
nsit add --rule 'Freeze the pricing page' --why 'campaign running' --expires-when 'date:2020-01-31' --id old-date >/dev/null 2>&1
nsit add --rule 'No deploys on Friday' --why 'holiday cover' --expires-when "date:$(date -u +%Y-%m-%d)" --id today-date >/dev/null 2>&1
nsit add --rule 'Use the staging bucket' --why 'migration' --expires-when 'date:2099-12-31' --id future-date >/dev/null 2>&1
out="$(start)"
contains "$out" "retired: Freeze the pricing page (its end date 2020-01-31 has come)"
contains "$out" "retired: No deploys on Friday (its end date $(date -u +%Y-%m-%d) has come)"
lacks "$out" "retired: Use the staging bucket"
missing "$(rule_file rules old-date)"
exists "$(rule_file archive old-date)"
exists "$(rule_file rules future-date)"
a="$(cat "$(rule_file archive old-date)")"
contains "$a" "status: expired"
contains "$a" "ended: $(date -u +%Y-%m-%d)"
contains "$a" "end_reason: its end date 2020-01-31 has come (date:2020-01-31)"

t "an expired rule is not brought back, and the map lists it as retired with the reason"
lacks "$out" "Freeze the pricing page (why"
is_empty "$(start | grep -F 'Freeze the pricing page')"
contains "$(cat "$PROJECT/.claude/nsit/map.md")" "Freeze the pricing page (why: campaign running"
contains "$(sed -n '/## Retired/,$p' "$PROJECT/.claude/nsit/map.md")" "(expired: its end date 2020-01-31 has come"
contains "$(nsit list --all)" "old-date"
lacks "$(nsit list)" "old-date"
cleanup_project

t "file-exists and file-missing"
new_project plain
nsit add --rule 'Write migrations by hand' --why 'no tool yet' --expires-when 'file-exists:db/migrate.sh' --id fe >/dev/null 2>&1
nsit add --rule 'Mirror changes into web/y.ts' --why 'two copies for now' --expires-when 'file-missing:web/y.ts' --id fm >/dev/null 2>&1
is_empty "$(start | grep retired)"
exists "$(rule_file rules fe)"
exists "$(rule_file rules fm)"
mkdir -p "$PROJECT/db" && : > "$PROJECT/db/migrate.sh"
rm "$PROJECT/web/y.ts"
out="$(nsit check)"
contains "$out" "retired: Write migrations by hand (db/migrate.sh now exists)"
contains "$out" "retired: Mirror changes into web/y.ts (web/y.ts is gone)"
missing "$(rule_file rules fe)"
missing "$(rule_file rules fm)"
cleanup_project

t "outside git, merged: and tag: keep the rule, with no error"
new_project plain
nsit add --rule 'Leave the checkout page alone' --why 'redesign in flight' --expires-when 'merged:redesign' --id mb >/dev/null 2>&1
nsit add --rule 'Keep the v1 API' --why 'clients' --expires-when 'tag:v2.0' --id tg >/dev/null 2>&1
err="$(start 2>&1 >/dev/null)"
is_empty "$err"
contains "$(start)" "Leave the checkout page alone"
exists "$(rule_file rules mb)"
exists "$(rule_file rules tg)"
cleanup_project

t "tag: kept until the tag exists"
new_project git
nsit add --rule 'Keep the v1 API' --why 'clients' --expires-when 'tag:v2.0' --id tg >/dev/null 2>&1
git_tag v1.9 >/dev/null
is_empty "$(start | grep retired)"
git_tag v2.0 >/dev/null
contains "$(start)" "retired: Keep the v1 API (tag v2.0 exists)"
missing "$(rule_file rules tg)"
cleanup_project

t "merged: a branch just started, or not merged yet, keeps the rule"
new_project git
main="$(git symbolic-ref --short HEAD)"
nsit add --rule 'Leave the checkout page alone' --why 'redesign in flight' --expires-when 'merged:redesign' --id mb >/dev/null 2>&1
nsit add --rule 'Use the old header' --why 'new one coming' --expires-when 'merged:feature/header' --id mh >/dev/null 2>&1
g checkout -qb redesign
is_empty "$(start | grep retired)"                 # on the branch itself
g checkout -q "$main"
is_empty "$(start | grep retired)"                 # branch exists, nothing new on it
g checkout -q redesign
echo 'new' > "$PROJECT/web/checkout.ts"; g add web; g commit -qm 'redesign checkout'
is_empty "$(start | grep retired)"                 # on the branch, with new work: still not merged
g checkout -q "$main"
is_empty "$(start | grep retired)"                 # work on the branch, not merged
exists "$(rule_file rules mb)"

t "merged: a merge commit retires the rule, also after the branch is deleted"
g merge -q --no-ff -m "Merge branch 'redesign'" redesign
g branch -qD redesign
contains "$(start)" "retired: Leave the checkout page alone (branch redesign was merged)"
missing "$(rule_file rules mb)"
exists "$(rule_file rules mh)"

t "merged: a GitHub pull request merge names the branch"
g checkout -qb feature/header
echo 'h' > "$PROJECT/web/header.ts"; g add web; g commit -qm 'new header'
g checkout -q "$main"
g merge -q --no-ff -m 'Merge pull request #12 from someone/feature/header' feature/header
g branch -qD feature/header
contains "$(start)" "retired: Use the old header (branch feature/header was merged)"
missing "$(rule_file rules mh)"
cleanup_project

t "merged: a merge from before the rule was made doesn't count"
new_project git
main="$(git symbolic-ref --short HEAD)"
g checkout -qb develop
echo 'd' > "$PROJECT/web/d.ts"; g add web; GIT_COMMITTER_DATE='2020-01-01T00:00:00Z' g commit -qm 'old work'
g checkout -q "$main"
GIT_COMMITTER_DATE='2020-01-02T00:00:00Z' g merge -q --no-ff -m "Merge branch 'develop'" develop
nsit add --rule 'Hold the release notes' --why 'waiting for develop' --expires-when 'merged:develop' --id dv >/dev/null 2>&1
is_empty "$(start | grep retired)"
exists "$(rule_file rules dv)"
cleanup_project

t "merged: a fast-forward merge of newer work retires the rule"
new_project git
main="$(git symbolic-ref --short HEAD)"
nsit add --rule 'Keep both login forms' --why 'migration' --expires-when 'merged:login-v2' --id ff >/dev/null 2>&1
g checkout -qb login-v2
echo 'v2' > "$PROJECT/web/login.ts"; g add web
GIT_COMMITTER_DATE='2099-01-01T00:00:00Z' g commit -qm 'login v2'
g checkout -q "$main"
is_empty "$(start | grep retired)"
g merge -q --ff-only login-v2
contains "$(start)" "retired: Keep both login forms (branch login-v2 was merged)"
cleanup_project

t "an expired folder rule is no longer shown for its files"
new_project plain
nsit add --rule 'Validate with the old schema' --why 'until v2' --scope paths --paths 'src/api/**' \
  --expires-when 'file-exists:src/api/schema-v2.ts' --id sv >/dev/null 2>&1
export SID=e1
contains "$(json_file Edit "$PROJECT/src/api/x.ts" | hook pre-tool-use)" "Validate with the old schema"
: > "$PROJECT/src/api/schema-v2.ts"
start >/dev/null
export SID=e2
is_empty "$(json_file Edit "$PROJECT/src/api/x.ts" | hook pre-tool-use)"
unset SID
cleanup_project
