# Regression tests from the first run on a real project (a .NET monolith with 38 ADRs):
#   - only a few ADRs were read before session start hit its time limit;
#   - entries were garbled: an empty field (no date) shifted the decision text into the `dated` field;
#   - "- **Status:** Agreed" lines were not read;
#   - the release was "unknown" although CLAUDE.md names the current stage.

t "38 ADRs in the bold-list style are all read, in one session start, quickly"
new_project git
add_bold_adrs 38
start="$(date +%s)"
out="$(json_start | hook session-start)"
end="$(date +%s)"
if [ $((end - start)) -le 3 ]; then pass; else fail "session start took $((end - start))s"; fi
active="$(ls "$PROJECT"/.claude/nsit/rules/ | wc -l | tr -d ' ')"
archived="$(ls "$PROJECT"/.claude/nsit/archive/ | wc -l | tr -d ' ')"
# 38 ADRs: 6 proposed + 19 agreed/partly superseded (kept in rules/), 13 deferred or superseded (archive/).
if [ "$((active + archived))" -eq 38 ]; then pass; else fail "expected 38 entries, got $active active + $archived archived"; fi
missing "$PROJECT/.claude/nsit/rules/adr-0000-template.md"
contains "$out" "learned 38 decision(s)"
contains "$out" "6 proposed decision(s) are not agreed yet"

t "every field lands in its place"
f="$(nsit show adr-0001-topic-number-1)"
contains "$f" "rule: Topic 1 — a dash, code and bold in the title: The service for topic 1 is a single deployable modular monolith"
contains "$f" "dated: 2026-10-02"
contains "$f" "who: Ann, Claude"
contains "$f" "status: active"
lacks "$(printf '%s\n' "$f" | grep '^rule:')" "must not end up"
contains "$f" "why: Why topic 1 needed deciding. This paragraph must not end up in the decision. (docs/adr/0001-topic-number-1.md)"
contains "$(nsit show adr-0002-topic-number-2)" "status: active"
contains "$(nsit show adr-0003-topic-number-3)" "status: active"
contains "$(nsit show adr-0004-topic-number-4)" "status: deferred"
contains "$(nsit show adr-0005-topic-number-5)" "status: superseded"
contains "$(nsit show adr-0006-topic-number-6)" "status: proposed"
exists "$PROJECT/.claude/nsit/archive/adr-0005-topic-number-5.md"

t "an ADR with no date and no status is still read right (empty fields don't shift)"
printf '# Use queues\n\n## Decision\n\nJobs go through a queue.\n' > "$PROJECT/docs/adr/0100-use-queues.md"
nsit scan >/dev/null
f="$(nsit show adr-0100-use-queues)"
contains "$f" "rule: Use queues: Jobs go through a queue."
contains "$f" "dated: $(date -u +%Y-%m-%d)"
contains "$f" "status: active"

t "the map lists decisions newest first, proposed ones apart, nothing garbled"
map="$(cat "$PROJECT/.claude/nsit/map.md")"
contains "$map" "## Proposed, not agreed yet"
contains "$map" "- [active] Topic 1 — a dash"
lacks "$map" "dated:"
first="$(printf '%s\n' "$map" | grep -m1 '^- \[active\]')"
contains "$first" "Use queues"

t "an ADR entry follows its ADR: edited text, then superseded"
sed 's/Jobs go through a queue./Jobs go through a durable queue./' "$PROJECT/docs/adr/0100-use-queues.md" > "$T_ROOT/x" && mv "$T_ROOT/x" "$PROJECT/docs/adr/0100-use-queues.md"
contains "$(nsit scan)" "updated 1 entry whose source changed"
contains "$(nsit show adr-0100-use-queues)" "durable queue"
printf '# Use queues\n\n- **Status:** Superseded by ADR-0101\n\n## Decision\n\nJobs go through a durable queue.\n' > "$PROJECT/docs/adr/0100-use-queues.md"
contains "$(nsit scan)" "moved to the archive, their ADR is no longer in force: adr-0100-use-queues"
exists "$PROJECT/.claude/nsit/archive/adr-0100-use-queues.md"
missing "$PROJECT/.claude/nsit/rules/adr-0100-use-queues.md"

t "an entry garbled by the old scan is repaired on the next scan"
cat > "$PROJECT/.claude/nsit/rules/adr-0001-topic-number-1.md" <<'DOC'
---
id: adr-0001-topic-number-1
kind: decision
rule: Topic 1:
when: 2026-12-10T14:14:08Z
dated: The service for topic 1 is a single deployable modular monolith
source: docs/adr/0001-topic-number-1.md
status: active
---
DOC
nsit scan >/dev/null
f="$(nsit show adr-0001-topic-number-1)"
contains "$f" "dated: 2026-10-02"
contains "$f" "when: 2026-12-10T14:14:08Z"

t "a person's own entry with the same id is never overwritten"
nsit add --id adr-0002-topic-number-2 --rule 'My own rule' --why 'mine' >/dev/null 2>&1 || true
rm -f "$PROJECT/.claude/nsit/rules/adr-0002-topic-number-2.md"
nsit add --id adr-0002-topic-number-2 --rule 'My own rule' --why 'mine' >/dev/null 2>&1
nsit scan >/dev/null
contains "$(nsit show adr-0002-topic-number-2)" "rule: My own rule"

t "half-written files left by a stopped session are cleaned up"
touch "$PROJECT/.claude/nsit/rules/adr-0009-x.md.tmp.123"
touch -t 202001010000 "$PROJECT/.claude/nsit/rules/adr-0009-x.md.tmp.123"
nsit scan >/dev/null
missing "$PROJECT/.claude/nsit/rules/adr-0009-x.md.tmp.123"
cleanup_project

t "release: the current stage named in CLAUDE.md is read, and it has not shipped"
new_project plain
printf '# P\n\n- Current stage: **POC, v1.1 Hosting and desktop app**. Build only what it needs.\n' > "$PROJECT/CLAUDE.md"
nsit add --rule 'No Azure yet' --why 'home host first' --release pre:1.1 >/dev/null 2>&1
out="$(json_start | hook session-start)"
contains "$out" "Current release: 1.1 (in progress: v1.1 Hosting and desktop app; from CLAUDE.md)"
lacks "$out" "retired:"
contains "$(cat "$PROJECT/.claude/nsit/map.md")" "Current: 1.1 (in progress"

t "release: the stage moving on means the earlier version shipped"
printf '# P\n\n- Current stage: **v1.2 SaaS**.\n' > "$PROJECT/CLAUDE.md"
contains "$(nsit scan)" "retired: No Azure yet"
cleanup_project

t "release: a scope table row marked (current) is read too"
new_project plain
printf '| Version | Contents |\n| --- | --- |\n| v1.0 Dogfood | Board |\n| v1.1 Hosting and desktop app (current) | Home host |\n' > "$PROJECT/README.md"
rm -f "$PROJECT/CLAUDE.md"
nsit add --rule 'x' --why 'y' >/dev/null 2>&1
contains "$(nsit digest)" "Current release: 1.1 (in progress: v1.1 Hosting and desktop app; from README.md)"
cleanup_project

t "release: Directory.Build.props version is read"
new_project plain
printf '<Project>\n  <PropertyGroup>\n    <Version>2.3.1</Version>\n  </PropertyGroup>\n</Project>\n' > "$PROJECT/Directory.Build.props"
nsit add --rule 'x' --why 'y' >/dev/null 2>&1
contains "$(nsit digest)" "Current release: 2.3.1 (from Directory.Build.props)"
not_ok nsit add --rule 'Too late' --why 'shipped' --release pre:2.0
contains "$(nsit add --rule 'Already on' --why 'shipped' --release post:2.0 2>&1)" "saved decision"
contains "$(nsit show already-on)" "status: active"
cleanup_project

t "paths with spaces work"
T_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/nsit test.XXXXXX")"
PROJECT="$T_ROOT/my project"
mkdir -p "$PROJECT"
export CLAUDE_PROJECT_DIR="$PROJECT" CLAUDE_PLUGIN_DATA="$T_ROOT/plugin data"
cd "$PROJECT"
add_bold_adrs 3
nsit scan >/dev/null
exists "$PROJECT/.claude/nsit/rules/adr-0001-topic-number-1.md"
exists "$T_ROOT/plugin data"
cleanup_project

t "Windows line endings (CRLF) in ADRs and CLAUDE.md are read cleanly"
new_project plain
mkdir -p "$PROJECT/docs/adr"
printf -- '---\r\nstatus: accepted\r\ndate: 2026-01-02\r\n---\r\n# ADR-0007: Colours come only from theme tokens\r\n\r\n## Decision\r\n\r\nComponents take colours only from the theme tokens.\r\n' > "$PROJECT/docs/adr/0007-colours.md"
printf -- '# P\r\n\r\n- Current stage: **v2.0 Launch**.\r\n' > "$PROJECT/CLAUDE.md"
nsit scan >/dev/null
f="$(nsit show adr-0007-colours)"
contains "$f" "rule: Colours come only from theme tokens: Components take colours only from the theme tokens."
contains "$f" "dated: 2026-01-02"
lacks "$f" "[redacted]"
contains "$(nsit digest)" "Current release: 2.0 (in progress: v2.0 Launch; from CLAUDE.md)"
cleanup_project

t "prose about tokens and passwords is not mistaken for a secret"
new_project empty
out="$(printf 'Removed members keep their tokens: Removing keeps the row. Password: Changing it signs you out.\n' | nsit redact)"
lacks "$out" "[redacted]"
out="$(printf 'password: hunter2x token: abc123def API_TOKEN = plainword\n' | nsit redact)"
lacks "$out" "hunter2x"
lacks "$out" "abc123def"
lacks "$out" "plainword"
cleanup_project

t ".env values of ordinary names (the project's own name) are not hidden, and paths stay intact"
new_project plain
printf 'POSTGRES_USER=shopapp\nPOSTGRES_DB=shopapp\nPOSTGRES_PASSWORD=shopapp-dev-pw\nJWT_SIGNING=k\nRANDOM_THING=a8f3k2m9q7w1z5x0\n' > "$PROJECT/.env"
mkdir -p "$PROJECT/docs/adr"
printf '# ADR-0016: shopapp tracks itself\n\n- **Status:** Agreed\n\n## Decision\n\nThe shopapp project tracks its own work; the dev password is shopapp-dev-pw.\n' > "$PROJECT/docs/adr/0016-shopapp-tracks-itself.md"
out="$(nsit scan)"
lacks "$out" "may be stale"
f="$(nsit show adr-0016-shopapp-tracks-itself)"
contains "$f" "anchors: docs/adr/0016-shopapp-tracks-itself.md"
contains "$f" "source: docs/adr/0016-shopapp-tracks-itself.md"
contains "$f" "rule: shopapp tracks itself: The shopapp project tracks its own work"
lacks "$f" "shopapp-dev-pw"
out="$(printf 'id a8f3k2m9q7w1z5x0 here\n' | nsit redact)"
lacks "$out" "a8f3k2m9q7w1z5x0"
cleanup_project

t "parallel nsit commands don't trip over each other's map file"
new_project plain
add_bold_adrs 12
nsit scan >/dev/null
errs="$( (nsit map >/dev/null & nsit map >/dev/null & nsit scan >/dev/null & nsit map >/dev/null & wait) 2>&1 )"
is_empty "$errs"
exists "$PROJECT/.claude/nsit/map.md"
is_empty "$(ls "$PROJECT"/.claude/nsit/state/ | grep 'map.md.new')"
cleanup_project

t "an entry made by the first version of the scan, with a wrongly redacted path, is healed"
new_project plain
mkdir -p "$PROJECT/docs/adr" "$PROJECT/.claude/nsit/rules"
printf '# ADR-0016: shopapp tracks itself\n\n- **Status:** Superseded by ADR-0020\n- **Date:** 2026-10-06\n\n## Context\n\nWe need one place for our own work. A second sentence.\n\n## Decision\n\nThe project tracks itself.\n' > "$PROJECT/docs/adr/0016-shopapp-tracks-itself.md"
cat > "$PROJECT/.claude/nsit/rules/adr-0016-shopapp-tracks-itself.md" <<'DOC'
---
id: adr-0016-shopapp-tracks-itself
kind: decision
rule: shopapp tracks itself:
why: see docs/adr/0016-[redacted]-tracks-itself.md
who: written in docs/adr/0016-[redacted]-tracks-itself.md
when: 2026-12-10T14:17:43Z
dated: The project tracks itself.
anchors: docs/adr/0016-[redacted]-tracks-itself.md
source: docs/adr/0016-[redacted]-tracks-itself.md
status: active
---
DOC
out="$(nsit map)"
lacks "$out" "may be stale"
lacks "$out" "[redacted]"
missing "$PROJECT/.claude/nsit/rules/adr-0016-shopapp-tracks-itself.md"
f="$(nsit show adr-0016-shopapp-tracks-itself)"
contains "$f" "status: superseded"
contains "$f" "source: docs/adr/0016-shopapp-tracks-itself.md"
contains "$f" "why: We need one place for our own work. A second sentence. (docs/adr/0016-shopapp-tracks-itself.md)"
contains "$f" "dated: 2026-10-06"
contains "$f" "when: 2026-12-10T14:17:43Z"
cleanup_project

t "newest first means newest first: by date, then by ADR number"
new_project plain
mkdir -p "$PROJECT/docs/adr"
for n in 0008 0022 0018 0033 0002; do
  d=2026-10-06; [ "$n" = 0033 ] && d=2026-11-30; [ "$n" = 0002 ] && d=2026-10-01
  printf '# ADR-%s: Topic %s\n\n- **Status:** Agreed\n- **Date:** %s\n\n## Decision\n\nText %s.\n' "$n" "$n" "$d" "$n" > "$PROJECT/docs/adr/$n-topic.md"
done
order="$(nsit map | grep '^- \[active\]' | sed 's/.*\[adr-\([0-9]*\)-topic\]$/\1/' | tr '\n' ' ')"
contains "$order" "0033 0022 0018 0008 0002"
cleanup_project

t "an ADR with no Context keeps its Consequences as the why, or points to the file"
new_project plain
mkdir -p "$PROJECT/docs/adr"
printf '# Use queues\n\n## Decision\n\nJobs go through a queue.\n\n## Consequences\n\nRetries become cheap.\n' > "$PROJECT/docs/adr/0100-use-queues.md"
printf '# Use logs\n\n## Decision\n\nWe log.\n' > "$PROJECT/docs/adr/0101-use-logs.md"
nsit scan >/dev/null
contains "$(nsit show adr-0100-use-queues)" "why: Retries become cheap. (docs/adr/0100-use-queues.md)"
contains "$(nsit show adr-0101-use-logs)" "why: see docs/adr/0101-use-logs.md"
cleanup_project
