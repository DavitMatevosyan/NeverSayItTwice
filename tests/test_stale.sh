# Job 2b, notice stale instructions: CLAUDE.md lines and saved entries that name a file, script, make target
# or code name the project no longer has. Reported at session start, never changed or deleted.

stale_lines() { printf '%s\n' "$1" | grep -c 'may be stale: ' || true; }
start() { json_start | hook session-start; }

t "a fresh project with correct instructions: nothing flagged"
new_project plain
out="$(start)"
lacks "$out" "may be stale"
missing "$PROJECT/.claude"

t "rename a file named in CLAUDE.md and in an entry's anchors: both flagged, nothing else"
new_project plain
cat > "$PROJECT/CLAUDE.md" <<'DOC'
# Project

- Run tests with `make test`.
- Request handlers live in `src/api/x.ts`; keep them thin.
- Push to `origin/main` only through a PR, and work on `feature/<name>` branches.
- Docs: https://example.invalid/docs and `https://example.invalid/api`, see `example.invalid` too.
- Sources are `src/**/*.ts`; secrets go in `.env`; types from `@types/node`; logs in `/var/log/app.log`.
- Run `npm test` before pushing; edit `~/.gitconfig` if needed; version `v1.4.0`.

```bash
cat src/does-not-exist.ts
echo "built `src/gone/version.ts`"
```
DOC
nsit logic 'Request handling' --how 'parse, validate, call the service' --anchors 'src/api/x.ts' >/dev/null 2>&1
before="$(cksum < "$PROJECT/CLAUDE.md")"
lacks "$(start)" "may be stale"
mv "$PROJECT/src/api/x.ts" "$PROJECT/src/api/handlers.ts"
out="$(start)"
contains "$out" 'may be stale: CLAUDE.md:4 "- Request handlers live in `src/api/x.ts`; keep them thin." (missing: src/api/x.ts)'
contains "$out" "may be stale: Request handling: parse, validate, call the service"
contains "$out" "(missing: src/api/x.ts)"
ok test "$(stale_lines "$out")" = 2
contains "$out" "propose one replacement edit to the person"
ok test "$(cksum < "$PROJECT/CLAUDE.md")" = "$before"

t "the entry is kept, not deleted"
exists "$PROJECT/.claude/nsit/logic/logic-request-handling.md"
cleanup_project

t "npm scripts and make targets that are gone"
new_project plain
printf '{\n  "name": "shop",\n  "scripts": {\n    "build": "tsc",\n    "lint": "eslint .", "test:unit": "vitest"\n  }\n}\n' > "$PROJECT/package.json"
printf 'test:\n\techo ok\nlint fmt: deps\n\techo lint\n' > "$PROJECT/Makefile"
cat > "$PROJECT/CLAUDE.md" <<'DOC'
- Build with `npm run build`, lint with `pnpm lint`, unit tests with `npm run test:unit`.
- Deploy with `yarn deploy` and `npm run release && npm run build`.
- `make test`, `make -j4 lint`, `make fmt`, `make docs`, `yarn add left-pad`, `pnpm install`.
DOC
out="$(start)"
lacks "$out" "CLAUDE.md:1"
contains "$out" 'CLAUDE.md:2 "- Deploy with `yarn deploy` and `npm run release && npm run build`." (missing: npm script "deploy", npm script "release")'
contains "$out" '(missing: make target "docs")'
ok test "$(stale_lines "$out")" = 2
missing "$PROJECT/.claude"   # only reported: nothing is written for it
cleanup_project

t "make without a Makefile, and npm scripts without a package.json at the top"
new_project empty
printf -- '- Run `make test` before pushing.\n- Run `npm run build` in each package.\n' > "$PROJECT/CLAUDE.md"
out="$(start)"
contains "$out" "(missing: Makefile)"
lacks "$out" "npm script"
cleanup_project

t "a file name without a folder is fine anywhere in the project, flagged when gone"
new_project plain
add_docs
printf -- '- Retries are in `retry.ts`.\n- Old config in `legacy.yml`.\n- See `README.md` and `docs/adr`.\n' > "$PROJECT/CLAUDE.md"
mkdir -p "$PROJECT/node_modules/x" && : > "$PROJECT/node_modules/x/legacy.yml"
out="$(start)"
lacks "$out" "retry.ts"
lacks "$out" "README.md"
lacks "$out" "docs/adr"
contains "$out" '(missing: legacy.yml)'
ok test "$(stale_lines "$out")" = 1
cleanup_project

t "a code name in anchors is checked against the code"
new_project plain
add_docs
printf 'export function retryPayment() {}\n' > "$PROJECT/src/billing/retry.ts"
nsit logic 'Payment retries' --how 'three tries' --anchors 'src/billing,retryPayment' >/dev/null 2>&1
nsit add --rule 'Call chargeCard only from the worker' --why 'idempotency' --anchors 'chargeCard' --id cc >/dev/null 2>&1
out="$(nsit check)"
lacks "$out" "Payment retries"
contains "$out" "may be stale: Call chargeCard only from the worker"
contains "$out" "(missing: chargeCard)"
printf 'export function retryCharge() {}\n' > "$PROJECT/src/billing/retry.ts"
mkdir -p "$PROJECT/node_modules/old" && printf 'retryPayment\n' > "$PROJECT/node_modules/old/index.js"
out="$(nsit check)"
contains "$out" "may be stale: Payment retries: three tries"
contains "$out" "(missing: retryPayment)"
cleanup_project

t "CLAUDE.md in .claude/ is checked too"
new_project plain
mkdir -p "$PROJECT/.claude"
printf -- '- Generated code is in `src/gen/`.\n' > "$PROJECT/.claude/CLAUDE.md"
contains "$(start)" 'may be stale: .claude/CLAUDE.md:1'
cleanup_project
