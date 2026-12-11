# The project map: on a fresh copy (empty, no git, git, monolith) the plugin reads what the project states
# (release, CHANGELOG, glossary, ADRs), stores decisions, terms and key logic with their dates, and builds
# .claude/nsit/map.md.

M=".claude/nsit/map.md"

t "empty: a scan of an empty folder writes nothing"
new_project empty
is_empty "$(nsit scan)"
missing "$PROJECT/.claude"

t "empty: the map is built from what gets saved, every entry dated"
nsit term Tenant --means 'one paying customer organisation' --aka 'org, customer' --who Davit >/dev/null 2>&1
nsit logic 'Invoice rounding' --how 'round per line, then sum' --why 'matches the tax office' --anchors 'src/billing' >/dev/null 2>&1
nsit add --rule 'Freeze the public API' --why 'clients pin it' --release pre:2.0 >/dev/null 2>&1
nsit scan >/dev/null
map="$(cat "$PROJECT/$M")"
contains "$map" "Tenant: one paying customer organisation (Davit, $(date -u +%Y-%m-%d))"
contains "$map" "Invoice rounding: round per line, then sum Why: matches the tax office (files: src/billing; $(date -u +%Y-%m-%d))"
contains "$map" "Freeze the public API (why: clients pin it"
contains "$map" "until release 2.0"
contains "$map" "Current: unknown"
for f in "$PROJECT"/.claude/nsit/rules/*.md "$PROJECT"/.claude/nsit/terms/*.md "$PROJECT"/.claude/nsit/logic/*.md; do
  contains "$(cat "$f")" "dated: 20"
  contains "$(cat "$f")" "when: 20"
  contains "$(cat "$f")" "verified: 20"
done

t "empty: term and logic refuse a missing meaning, missing anchors and duplicates"
not_ok nsit term Tenant --means 'again'
not_ok nsit term Widget
not_ok nsit logic 'No files' --how 'x'
not_ok nsit add --rule 'Bad phase' --why 'x' --release during
cleanup_project

for kind in plain git monolith; do
  new_project "$kind"
  add_docs

  t "$kind: session start reads the glossary, the ADRs and the release"
  out="$(json_start | hook session-start)"
  contains "$out" "learned 5 term(s)"
  contains "$out" "learned 2 decision(s)"
  contains "$out" "Current release: 1.4.0 (from package.json)"
  contains "$out" "no key logic recorded yet"
  exists "$PROJECT/$M"

  t "$kind: terms from every glossary format, with source and date"
  for term in tenant sku cart order ledger; do exists "$PROJECT/.claude/nsit/terms/term-$term.md"; done
  missing "$PROJECT/.claude/nsit/terms/term-install.md"
  contains "$(nsit show term-sku)" "means: stock keeping unit, the sellable variant of a product."
  contains "$(nsit show term-ledger)" "source: README.md:"
  contains "$(nsit show term-order)" "who: written in README.md"

  t "$kind: ADRs become dated decisions; superseded ones go to the archive; boilerplate is skipped"
  contains "$(nsit show adr-0003-use-mongo)" "who: Sara, Davit"
  contains "$(nsit show adr-0003-use-mongo)" "dated: 2024-06-15"
  contains "$(nsit show adr-0003-use-mongo)" "Chosen option: Mongo"
  exists "$PROJECT/.claude/nsit/archive/adr-0002-use-postgres.md"
  contains "$(nsit show adr-0002-use-postgres)" "status: superseded"
  contains "$(nsit show adr-0002-use-postgres)" "dated: 2024-02-01"
  not_ok nsit show adr-0001-record-architecture-decisions

  t "$kind: the map holds release history, decisions, terms and what retired"
  map="$(cat "$PROJECT/$M")"
  contains "$map" "- 1.4.0 (2024-07-01)"
  contains "$map" "Use Mongo for orders"
  contains "$map" "Ledger: the append-only list of money movements."
  contains "$map" "(superseded)"

  t "$kind: a second scan adds nothing and leaves the map file alone"
  touch "$T_ROOT/marker"; sleep 1
  out="$(nsit scan)"
  lacks "$out" "learned"
  is_empty "$(find "$PROJECT/.claude/nsit" -type f -newer "$T_ROOT/marker")"

  t "$kind: a deleted term is not imported again over the person's choice"
  mv "$PROJECT/.claude/nsit/terms/term-cart.md" "$PROJECT/.claude/nsit/archive/"
  nsit scan >/dev/null
  missing "$PROJECT/.claude/nsit/terms/term-cart.md"

  cleanup_project
done

t "release: pre and post decisions follow a git tag"
new_project git
add_docs
nsit add --rule 'Keep the v1 checkout page' --why 'redesign not done' --release pre:2.0 >/dev/null 2>&1
nsit add --rule 'Use the new checkout page' --why 'redesign done' --release post:2.0 >/dev/null 2>&1
out="$(json_start | hook session-start)"
contains "$out" "Keep the v1 checkout page"
lacks "$out" "Use the new checkout page"
contains "$out" "1 decision(s) start only after a release ships"
git_tag v2.0
out="$(json_start | hook session-start)"
contains "$out" "retired: Keep the v1 checkout page (it applied until release 2.0"
contains "$out" "now applies: Use the new checkout page"
exists "$PROJECT/.claude/nsit/archive/keep-the-v1-checkout-page.md"
contains "$(nsit show keep-the-v1-checkout-page)" "end_reason: release 2.0 shipped"
contains "$(nsit show use-the-new-checkout-page)" "started: 20"
out="$(json_start | hook session-start)"
lacks "$out" "retired:"
contains "$out" "Use the new checkout page"
cleanup_project

t "release: 'until the next release' ends when the version moves (no git)"
new_project plain
add_docs
nsit add --rule 'No schema changes' --why 'release freeze' --release pre >/dev/null 2>&1
contains "$(nsit show no-schema-changes)" "release_base: 1.4.0"
lacks "$(nsit scan)" "retired:"
printf '{ "name": "shop", "version": "1.5.0" }\n' > "$PROJECT/package.json"
contains "$(nsit scan)" "retired: No schema changes"
cleanup_project

t "release: the CHANGELOG alone says a version shipped"
new_project plain
nsit add --rule 'Old login stays' --why 'migration' --release pre:1.3.0 >/dev/null 2>&1
printf '## [1.3.0] - 2024-05-02\n' > "$PROJECT/CHANGELOG.md"
contains "$(nsit scan)" "retired: Old login stays"
cleanup_project

t "terms: a prompt that uses a term (or its other name, or plural) gets its meaning once per session"
new_project plain
nsit term Tenant --means 'one paying customer organisation' --aka 'org' --who Davit >/dev/null 2>&1
nsit term SKU --means 'stock keeping unit' >/dev/null 2>&1
out="$(json_prompt "list all tenants with open invoices" | hook user-prompt-submit)"
contains "$out" "Tenant: one paying customer organisation (Davit,"
lacks "$out" "SKU"
is_empty "$(json_prompt "and the tenant name too" | hook user-prompt-submit)"
contains "$(printf '{"session_id":"s2","prompt":"which ORG owns it"}' | hook user-prompt-submit)" "Tenant:"
is_empty "$(printf '{"session_id":"s3","prompt":"maintenance window"}' | hook user-prompt-submit)"
cleanup_project

t "logic: opening a file a note describes shows the note once; other files stay quiet"
new_project plain
add_docs
nsit logic 'Payment retries' --how 'three tries, 1s/5s/30s, then a dead letter' --why 'the bank rate-limits' --anchors 'src/billing/' >/dev/null 2>&1
out="$(json_file Read "$PROJECT/src/billing/retry.ts" | hook pre-tool-use)"
contains "$out" "Payment retries: three tries"
contains "$out" "Why: the bank rate-limits"
is_empty "$(json_file Edit "$PROJECT/src/billing/retry.ts" | hook pre-tool-use)"
is_empty "$(json_file Read "$PROJECT/web/y.ts" | hook pre-tool-use)"
lacks "$(nsit scan)" "no key logic recorded"

t "logic: a note whose files moved is reported as maybe stale"
rm -rf "$PROJECT/src/billing"
contains "$(nsit scan)" "may be stale: Payment retries"
cleanup_project

t "secrets: a glossary holding a secret never reaches the store"
new_project plain
gh="$(fake_secret github)"
printf '## Glossary\n\n- **Deploy key**: %s\n- **Stage**: the test server\n' "$gh" > "$PROJECT/README.md"
nsit scan >/dev/null 2>&1
is_empty "$(grep -rl "$gh" "$PROJECT/.claude" "$CLAUDE_PLUGIN_DATA" 2>/dev/null)"
exists "$PROJECT/.claude/nsit/terms/term-stage.md"
cleanup_project

t "monolith: the scan reads a fixed set of files, not the tree, and stays fast"
new_project monolith
add_docs
start="$(date +%s)"; nsit scan >/dev/null; end="$(date +%s)"
if [ $((end - start)) -le 3 ]; then pass; else fail "scan took $((end - start))s"; fi
cleanup_project
