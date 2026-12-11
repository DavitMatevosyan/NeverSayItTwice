# Superseded decisions: read from ADRs (both directions), and retired by hand with nsit supersede.

adr() {  # adr NUMBER-SLUG STATUS [EXTRA LINE]
  printf '# ADR-%s: %s\n\n- **Status:** %s\n- **Date:** 2026-10-06\n%s\n\n## Context\n\nThis replaces nothing; ADR-0001 is mentioned in passing.\n\n## Decision\n\nDecision text for %s.\n' \
    "${1%%-*}" "$1" "$2" "${3:-}" "$1" > "$PROJECT/docs/adr/$1.md"
}

new_project git
mkdir -p "$PROJECT/docs/adr"
adr 0001-base "Agreed"
adr 0004-oracle-vm "Deferred (2026-10-30) · was Agreed · to be superseded by ADR-0015 once it is Agreed"
adr 0013-davit-merges "Agreed; partly superseded by ADR-0023 (merging, promoting and deploying)"
adr 0015-home-host "Proposed"
adr 0023-claude-delivers "Agreed. Davit decided it on 2026-11-16; partly superseded by ADR-0032 (promotions paused)"
adr 0029-code-graph "Superseded by ADR-0030 (2026-11-25: graphify removed). Was Agreed."
adr 0030-no-code-graph "Agreed"
adr 0031-new-auth "Agreed" "- **Supersedes:** ADR-0001"
adr 0032-dev-only "Agreed. Replaces the old deploy flow of ADR-0005 (2026-11-25)."
adr 0005-old-deploy "Agreed"
adr 0040-will-replace "Proposed. Will replace ADR-0030 once agreed."
nsit scan >/dev/null

t "superseded by: archived, with what replaced it"
f="$(nsit show adr-0029-code-graph)"
contains "$f" "status: superseded"
contains "$f" "replaced_by: ADR-0030"
exists "$PROJECT/.claude/nsit/archive/adr-0029-code-graph.md"

t "deferred / to be superseded: archived as deferred, no replacement yet"
f="$(nsit show adr-0004-oracle-vm)"
contains "$f" "status: deferred"
contains "$f" "replaced_by: "
lacks "$f" "replaced_by: ADR"

t "partly superseded: stays active, and says by what"
f="$(nsit show adr-0013-davit-merges)"
contains "$f" "status: active"
contains "$f" "partly_superseded_by: ADR-0023"
contains "$(nsit show adr-0023-claude-delivers)" "partly_superseded_by: ADR-0032"
contains "$(cat "$PROJECT/.claude/nsit/map.md")" "partly superseded by ADR-0023"

t "a newer ADR that says Supersedes / Replaces ADR-N retires that one"
f="$(nsit show adr-0001-base)"
contains "$f" "status: superseded"
contains "$f" "replaced_by: ADR-0031"
f="$(nsit show adr-0005-old-deploy)"
contains "$f" "status: superseded"
contains "$f" "replaced_by: ADR-0032"

t "dates, prose mentions and proposals that only plan to replace retire nothing"
contains "$(nsit show adr-0030-no-code-graph)" "status: active"
contains "$(nsit show adr-0040-will-replace)" "status: proposed"
missing "$PROJECT/.claude/nsit/archive/adr-0011-x.md"

t "the map lists retired ADRs with what replaced them"
map="$(cat "$PROJECT/.claude/nsit/map.md")"
contains "$map" "(superseded by ADR-0030)"
contains "$map" "(superseded by ADR-0031)"

t "nsit supersede --by retires an entry, and a later scan keeps it retired"
contains "$(nsit supersede adr-0013-davit-merges --by adr-0023-claude-delivers --why 'Claude merges now')" "superseded by adr-0023-claude-delivers"
f="$(nsit show adr-0013-davit-merges)"
contains "$f" "status: superseded"
contains "$f" "replaced_by: adr-0023-claude-delivers"
contains "$f" "end_reason: Claude merges now"
contains "$f" "ended_by: nsit supersede"
nsit scan >/dev/null
exists "$PROJECT/.claude/nsit/archive/adr-0013-davit-merges.md"
missing "$PROJECT/.claude/nsit/rules/adr-0013-davit-merges.md"
contains "$(cat "$PROJECT/.claude/nsit/map.md")" "(superseded by adr-0023-claude-delivers: Claude merges now)"

t "nsit supersede --rule saves the new decision and retires the old one"
nsit add --rule 'Use npm' --why 'default' >/dev/null 2>&1
out="$(nsit supersede use-npm --rule 'Use pnpm, not npm' --why 'we switched to pnpm' --who Davit 2>&1)"
contains "$out" "saved decision use-pnpm-not-npm"
contains "$out" "use-npm is superseded by use-pnpm-not-npm"
exists "$PROJECT/.claude/nsit/rules/use-pnpm-not-npm.md"
contains "$(nsit show use-npm)" "end_reason: we switched to pnpm"
contains "$(nsit list)" "Use pnpm, not npm"
lacks "$(nsit list)" "Use npm (why"
lacks "$(json_start | hook session-start)" "Use npm (why"

t "nsit supersede refuses what it can't do"
not_ok nsit supersede no-such-id --by use-pnpm-not-npm
not_ok nsit supersede use-npm --by use-pnpm-not-npm
not_ok nsit supersede use-pnpm-not-npm --by no-such-id
not_ok nsit supersede use-pnpm-not-npm --rule 'x'
contains "$(json_bash "nsit supersede use-pnpm-not-npm --by adr-0030-no-code-graph" | hook pre-tool-use)" '"allow"'
cleanup_project

t "Supersedes fields as real projects write them: parts, S3, dates"
new_project plain
mkdir -p "$PROJECT/docs/adr"
adr 0003-auth "Agreed"
adr 0004-hosting "Agreed"
adr 0006-storage "Agreed" '- **Supersedes:** the MinIO parts of ADR-0004 (the `minio` service and "MinIO via the S3 API")'
adr 0013-merges "Agreed"
adr 0023-delivers "Agreed" '- **Supersedes:** the parts of ADR-0013 that keep merging with Davit (2026-11-16)'
adr 0029-graph "Agreed"
adr 0030-no-graph "Agreed" '- **Supersedes:** ADR-0029'
adr 0031-list "Agreed" '- **Replaces:** 0003, 0013'
nsit scan >/dev/null
contains "$(nsit show adr-0004-hosting)" "status: active"
contains "$(nsit show adr-0004-hosting)" "partly_superseded_by: ADR-0006"
contains "$(nsit show adr-0013-merges)" "partly_superseded_by: ADR-0023"
contains "$(nsit show adr-0029-graph)" "status: superseded"
contains "$(nsit show adr-0003-auth)" "replaced_by: ADR-0031"
contains "$(nsit show adr-0013-merges)" "replaced_by: ADR-0031"
cleanup_project
