# shellcheck shell=bash
# Helpers for the never-say-it-twice tests. Plain bash 3.2 and POSIX tools, like the plugin itself.
# Each test gets a fresh temp project and a fresh plugin data folder, so nothing leaks between tests
# and nothing touches the real ~/.claude.

TESTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLUGIN="$(cd "$TESTS_DIR/../solution" && pwd)"
NSIT="$PLUGIN/bin/nsit"
HOOKS="$PLUGIN/hooks"

T_FAILS=0
T_COUNT=0
T_NAME=""

# new_project KIND: make a fresh project folder and cd into it. Sets PROJECT and the Claude Code variables.
#   empty     an empty folder: no git, no CLAUDE.md, nothing
#   plain     a few source files and a CLAUDE.md, no git
#   git       the same, as a git repo with one commit
#   monolith  a big generated tree (hundreds of folders, thousands of files), no git
new_project() {
  T_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/nsit-test.XXXXXX")"
  PROJECT="$T_ROOT/project"
  mkdir -p "$PROJECT"
  export CLAUDE_PROJECT_DIR="$PROJECT"
  export CLAUDE_PLUGIN_ROOT="$PLUGIN"
  export CLAUDE_PLUGIN_DATA="$T_ROOT/plugin-data"
  export HOME="$T_ROOT/home"
  mkdir -p "$HOME"
  unset NSIT_PROJECT_DIR CLAUDE_ENV_FILE
  case "$1" in
    empty) ;;
    plain|git) make_plain_files ;;
    monolith) make_monolith ;;
    *) echo "new_project: unknown kind $1" >&2; return 1 ;;
  esac
  if [ "$1" = git ]; then
    ( cd "$PROJECT" && git init -q && git -c user.name=Tester -c user.email=tester@example.invalid add -A \
      && git -c user.name=Tester -c user.email=tester@example.invalid commit -qm init ) || return 1
  fi
  cd "$PROJECT" || return 1
}

make_plain_files() {
  mkdir -p "$PROJECT/src/api" "$PROJECT/web"
  printf 'export const x = 1;\n' > "$PROJECT/src/api/x.ts"
  printf 'export const y = 2;\n' > "$PROJECT/web/y.ts"
  printf '# Project\n\n- Run tests with `make test`.\n' > "$PROJECT/CLAUDE.md"
  printf 'test:\n\techo ok\n' > "$PROJECT/Makefile"
}

# A big tree: 40 services x 10 packages x 8 files = 3200 source files in about 450 folders.
make_monolith() {
  local s p f dir
  s=1
  while [ $s -le 40 ]; do
    p=1
    while [ $p -le 10 ]; do
      dir="$PROJECT/services/svc$s/pkg$p"
      mkdir -p "$dir"
      f=1
      while [ $f -le 8 ]; do
        printf 'package pkg%s\n\nfunc F%s() int { return %s }\n' "$p" "$f" "$f" > "$dir/file$f.go"
        f=$((f + 1))
      done
      p=$((p + 1))
    done
    s=$((s + 1))
  done
  mkdir -p "$PROJECT/node_modules/dep/lib" "$PROJECT/docs"
  printf 'module.exports = 1;\n' > "$PROJECT/node_modules/dep/lib/index.js"
  printf '{ "name": "mono", "scripts": { "test": "go test ./...", "lint": "golangci-lint run" } }\n' > "$PROJECT/package.json"
  printf '# Monolith\n\n- Services live in `services/`.\n' > "$PROJECT/CLAUDE.md"
}

cleanup_project() { cd / && rm -rf "$T_ROOT"; }

# Run the CLI or a hook the way Claude Code does: stdin is the hook's JSON input.
nsit() { bash "$NSIT" "$@"; }
hook() { local name="$1"; shift; bash "$HOOKS/$name.sh" "$@"; }

# Hook input, hand-made like Claude Code's.
# The session is s1 unless SID says otherwise (a new session shows rules again).
json_prompt() { printf '{"session_id":"%s","hook_event_name":"UserPromptSubmit","prompt":"%s"}' "${SID:-s1}" "$1"; }
json_bash()   { printf '{"session_id":"%s","hook_event_name":"PreToolUse","tool_name":"Bash","tool_input":{"command":"%s"}}' "${SID:-s1}" "$1"; }
json_file()   { printf '{"session_id":"%s","hook_event_name":"PreToolUse","tool_name":"%s","tool_input":{"file_path":"%s"}}' "${SID:-s1}" "$1" "$2"; }
json_start()  { printf '{"session_id":"%s","hook_event_name":"SessionStart","source":"startup"}' "${SID:-s1}"; }

# --- assertions --------------------------------------------------------------------------------
pass() { T_COUNT=$((T_COUNT + 1)); }
fail() { T_COUNT=$((T_COUNT + 1)); T_FAILS=$((T_FAILS + 1)); echo "  FAIL [$T_NAME] $*"; }

ok()          { if "$@" >/dev/null 2>&1; then pass; else fail "expected success: $*"; fi; }
not_ok()      { if "$@" >/dev/null 2>&1; then fail "expected failure: $*"; else pass; fi; }
contains()    { case "$1" in *"$2"*) pass ;; *) fail "expected to contain '$2', got: $(printf '%s' "$1" | head -c 300)" ;; esac; }
lacks()       { case "$1" in *"$2"*) fail "expected NOT to contain '$2'" ;; *) pass ;; esac; }
is_empty()    { if [ -z "$1" ]; then pass; else fail "expected no output, got: $(printf '%s' "$1" | head -c 300)"; fi; }
exists()      { if [ -e "$1" ]; then pass; else fail "expected to exist: $1"; fi; }
missing()     { if [ -e "$1" ]; then fail "expected not to exist: $1"; else pass; fi; }

# Fake secrets are built here, at run time, from parts: a literal one in a repo file makes ./check FAIL.
fake_secret() {
  case "$1" in
    anthropic) printf '%s%s' "sk-" "ant-$(rep A 30)" ;;
    github)    printf '%s%s' "gh" "p_$(rep b 36)" ;;
    aws)       printf '%s%s' "AK" "IA$(rep Q 16)" ;;
    slack)     printf '%s%s' "xo" "xb-$(rep 1 12)" ;;
    url)       printf '%s%s' "https://admin" ":hunter2pass@db.example.invalid/x" ;;
    bearer)    printf '%s%s' "Bear" "er $(rep z 30)" ;;
  esac
}
rep() { local i=0 s=""; while [ $i -lt "$2" ]; do s="$s$1"; i=$((i + 1)); done; printf '%s' "$s"; }

# test NAME: start a named test case (for failure messages).
t() { T_NAME="$1"; }

# add_docs: a README glossary, three ADRs (one boilerplate, one superseded, one MADR with deciders),
# a CHANGELOG and a package.json version, the way real projects state them.
add_docs() {
  mkdir -p "$PROJECT/docs/adr" "$PROJECT/src/billing"
  cat > "$PROJECT/README.md" <<'DOC'
# Shop

## Glossary

- **Tenant**: one paying customer organisation; all data is partitioned by tenant.
- **SKU** - stock keeping unit, the sellable variant of a product.
- Cart: a basket that is not yet an order.

| Term | Meaning |
|---|---|
| Order | a paid cart |

Ledger
: the append-only list of money movements.

## Setup

- Install: run make.
DOC
  cat > "$PROJECT/docs/adr/0001-record-architecture-decisions.md" <<'DOC'
# 1. Record architecture decisions

Date: 2024-01-10

## Status

Accepted

## Decision

We will use Architecture Decision Records.
DOC
  cat > "$PROJECT/docs/adr/0002-use-postgres.md" <<'DOC'
# 2. Use Postgres for orders

Date: 2024-02-01

## Status

Superseded by [3. Use Mongo](0003-use-mongo.md)

## Decision

Orders live in Postgres.
DOC
  cat > "$PROJECT/docs/adr/0003-use-mongo.md" <<'DOC'
---
status: accepted
date: 2024-06-15
deciders: Sara, Davit
---
# Use Mongo for orders

## Decision Outcome

Chosen option: Mongo, because orders are documents.
DOC
  printf '# Changelog\n\n## [Unreleased]\n\n## [1.4.0] - 2024-07-01\n\n## [1.3.0] - 2024-05-02\n' > "$PROJECT/CHANGELOG.md"
  printf '{ "name": "shop", "version": "1.4.0" }\n' > "$PROJECT/package.json"
  printf 'export function retry() {}\n' > "$PROJECT/src/billing/retry.ts"
}

# git_tag NAME: tag the current state (makes a commit first if the repo has none).
git_tag() {
  ( cd "$PROJECT" && git -c user.name=Tester -c user.email=tester@example.invalid add -A \
    && git -c user.name=Tester -c user.email=tester@example.invalid commit -qm "release $1" --allow-empty \
    && git tag "$1" )
}

# add_bold_adrs N: N ADRs in the "- **Status:** / - **Date:** / - **Deciders:**" list style, with long status
# lines, a template, and every status a real project uses. Text is made up; only the layout is copied.
add_bold_adrs() {
  local n="$1" i num status
  mkdir -p "$PROJECT/docs/adr"
  cat > "$PROJECT/docs/adr/0000-template.md" <<'DOC'
# ADR-NNNN: Title

- **Status:** Proposed | Agreed | Rejected | Superseded by ADR-NNNN
- **Date:** YYYY-MM-DD
- **Deciders:** Ann, Claude

## Context

What is the problem?

## Decision

What we decided, stated in one or two sentences.
DOC
  i=1
  while [ "$i" -le "$n" ]; do
    num="$(printf '%04d' "$i")"
    case $((i % 6)) in
      0) status="Proposed" ;;
      1) status="Agreed" ;;
      2) status="Agreed. The requirement is Ann's (ABC-$i: a long explanation, with a date 2026-11-16, \"quotes\" and a; semicolon); the details were decided by Claude under ADR-0003." ;;
      3) status="Agreed; partly superseded by ADR-0004 (merging and deploying)" ;;
      4) status="Deferred (2026-10-30) · was Agreed · to be superseded by ADR-0005 once it is Agreed" ;;
      5) status="Superseded by ADR-0006 (2026-11-25: removed). Was Agreed." ;;
    esac
    cat > "$PROJECT/docs/adr/$num-topic-number-$i.md" <<DOC
# ADR-$num: Topic $i — a dash, \`code\` and **bold** in the title

- **Status:** $status
- **Date:** 2026-10-$(printf '%02d' $(( (i % 28) + 1 ))) (agreed in planning, 2026-10-05)
- **Deciders:** Ann, Claude

## Context

Why topic $i needed deciding. This paragraph must not end up in the decision.

## Decision

The service for topic $i is a single deployable **modular monolith** (minimal APIs, code-first, \`org_id\` everywhere); the frontend stays on **Vite**.

- Each module owns its schema.

## Consequences

- One deploy.
DOC
    i=$((i + 1))
  done
}
