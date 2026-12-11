# Secret hardening: whatever path a secret takes (a rule, a term, key logic, a learned command, a superseded
# rule's reason, a glossary, an ADR, a failed command), it never reaches the store, the backup or the
# session's temp files. Fake secrets are built at runtime so this file holds none.

unset TMPDIR; new_project plain
export TMPDIR="$T_ROOT/tmp"; mkdir -p "$TMPDIR"
export SID=sec1
gh="$(fake_secret github)"; ak="$(fake_secret anthropic)"; aws="$(fake_secret aws)"; sl="$(fake_secret slack)"
url="$(fake_secret url)"; be="$(fake_secret bearer)"
rnd="$(printf '%s' aB3x Q9mZ 7kL2 pR8t V4nW 6yC1 dF5g H0jK)"           # random-looking, no known shape
b64="$(printf '%s' dGhp cyBp cyBh IHNl Y3Jl dCB2 YWx1 ZTEy Mw==)"       # base64 with padding
envv="$(printf '%s' Zebra 42 Lamp 7)"; envw="$(printf '%s' sub dir pass 99)"
printf 'APP_TOKEN=%s\nPOSTGRES_DB=shopapp\n' "$envv" > "$PROJECT/.env.local"
mkdir -p "$PROJECT/backend"; printf 'DB_PASS=%s\nPOSTGRES_PASSWORD=shopapp\n' "$envw" > "$PROJECT/backend/.env"
all="$gh $ak $aws $sl $url ${be#* } $rnd $b64 $envv $envw"   # the bearer's token, not the word Bearer
secrets="$(printf '%s\n' $all | sed 's/[][\.*^$/]/\\&/g' | paste -sd '|' -)"
leaks() { grep -rlE "$secrets" "$PROJECT/.claude" "$CLAUDE_PLUGIN_DATA" "$TMPDIR" 2>/dev/null; }

t "every writer, every shape: nothing reaches the store, the backup or temp files"
nsit add --rule "Deploy with $gh and $rnd" --why "keys $ak $aws and $envv" --who "ops $sl" \
  --scope paths --paths "src/$envw/**" --avoid "curl $url" --anchors "src/x.ts" --separate >/dev/null 2>&1
nsit add --rule "Call the API with $be" --why "the gateway wants $b64" --scope task --task "deploy,$envv" --separate >/dev/null 2>&1
nsit term Gateway --means "the proxy at $url, token $gh" --aka "gw,$envv" >/dev/null 2>&1
nsit logic 'Auth flow' --how "sign with $rnd then send $b64" --why "uses $envw" --anchors 'src/auth' >/dev/null 2>&1
nsit learn --failed "deploy --token $gh" --works "make deploy" --why "token $envv is read from the vault" >/dev/null 2>&1
id="$(ls "$PROJECT/.claude/nsit/rules" | grep '^deploy-with' | sed 's/\.md$//')"
ok nsit supersede "$id" --rule 'Deploy from CI only' --why "the old key $aws leaked" --separate
printf '## Glossary\n\n- **Vault**: holds %s and %s\n' "$gh" "$envv" > "$PROJECT/README.md"
mkdir -p "$PROJECT/docs/adr"
printf '# 1. Use a vault\n\nDate: 2026-01-02\n\n## Status\n\nAccepted\n\n## Context\n\nKeys like %s and %s leaked.\n\n## Decision\n\nStore %s in the vault.\n' \
  "$rnd" "$envw" "$ak" > "$PROJECT/docs/adr/0001-use-a-vault.md"
json_fail() { printf '{"session_id":"%s","hook_event_name":"PostToolUseFailure","tool_name":"Bash","tool_input":{"command":"%s"},"error":"%s"}' "${SID:-s1}" "$1" "$2"; }
json_fail "curl -H x $url" "error: rejected $be $rnd $envv" | hook post-tool-use-failure >/dev/null
json_start | hook session-start >/dev/null
ok test -n "$(ls "$PROJECT/.claude/nsit/rules")"
exists "$PROJECT/.claude/nsit/map.md"
ok test -n "$(ls "$TMPDIR"/never-say-it-twice-*/ 2>/dev/null)"
is_empty "$(leaks)"
is_empty "$(find "$PROJECT/.claude" "$CLAUDE_PLUGIN_DATA" "$TMPDIR" | grep -E "$secrets")"

t "plain project words stay readable: the project name, paths, CamelCase names"
contains "$(cat "$PROJECT/.claude/nsit/map.md")" "Deploy from CI only"
nsit logic 'Outbox' --how 'see AddModuleDbContextWithOutboxAndRowLevelSecurity2 for the shop' --why 'x' \
  --anchors 'backend/shopapp/Modules.Billing/Infrastructure/very-long-folder-name-for-2026-release' >/dev/null 2>&1
o="$(cat "$PROJECT/.claude/nsit/logic/logic-outbox.md")"
contains "$o" "AddModuleDbContextWithOutboxAndRowLevelSecurity2 for the shop"
contains "$o" "anchors: backend/shopapp/Modules.Billing/Infrastructure/very-long-folder-name-for-2026-release"
t "a plain word under a secret-like name (a dev password) is hidden in text, kept in paths"
contains "$(printf 'db is shopapp\nanchors: src/shopapp\n' | nsit redact)" "db is [redacted]"
contains "$(printf 'db is shopapp\nanchors: src/shopapp\n' | nsit redact)" "anchors: src/shopapp"
contains "$(printf 'the shopapp db\n' | nsit redact)" "[redacted]"
contains "$(printf '(files: backend/shopapp/x.ts)\n' | nsit redact)" "backend/shopapp/x.ts"

t "a store written before a value was in .env is scrubbed at the next session start"
nsit add --rule 'Use the staging bucket shopbucket77' --why 'tests' >/dev/null 2>&1
printf 'BUCKET_URL=shopbucket77\n' >> "$PROJECT/.env.local"
out="$(json_start | hook session-start)"
contains "$out" "scrubbed"
is_empty "$(grep -rl shopbucket77 "$PROJECT/.claude" "$CLAUDE_PLUGIN_DATA" 2>/dev/null)"
lacks "$(json_start | hook session-start)" "scrubbed"
exists "$PROJECT/.claude/nsit/rules/use-the-staging-bucket-redacted.md"
missing "$PROJECT/.claude/nsit/rules/use-the-staging-bucket-shopbucket77.md"
unset SID TMPDIR
cleanup_project
