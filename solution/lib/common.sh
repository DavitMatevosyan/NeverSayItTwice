# shellcheck shell=bash
# Shared helpers for the never-say-it-twice hooks and the nsit CLI.
# Plain bash 3.2 (the macOS default) and POSIX tools only: no jq, Node or Python. No network calls.

US=$'\037'   # field separator for internal records (never collapses like a tab does in `read`)
NL=$'\n'

# Where the plugin lives, and where the project's store lives.
NSIT_PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
NSIT_COMMON_LIB="$NSIT_PLUGIN_ROOT/lib"   # the awk programs next to this file

# The project this session works in. In order: what SessionStart exported for this session, Claude Code's
# own variable (set for hooks), the nearest folder up that already has a store, the nearest folder up that
# looks like a project root, then the current folder. Works without git.
nsit_project_dir() {
  if [ -n "${NSIT_PROJECT_DIR:-}" ]; then printf '%s\n' "$NSIT_PROJECT_DIR"; return; fi
  if [ -n "${CLAUDE_PROJECT_DIR:-}" ]; then printf '%s\n' "$CLAUDE_PROJECT_DIR"; return; fi
  local d marker
  for marker in .claude/nsit .git CLAUDE.md .claude; do
    d="$(pwd)"
    while [ -n "$d" ] && [ "$d" != "/" ] && [ "$d" != "${HOME:-}" ]; do
      [ -e "$d/$marker" ] && { printf '%s\n' "$d"; return; }
      d="$(dirname "$d")"
    done
  done
  pwd
}

NSIT_PROJECT="$(nsit_project_dir)"
NSIT_DIR="$NSIT_PROJECT/.claude/nsit"
NSIT_RULES="$NSIT_DIR/rules"       # decisions: active rules, one file each (meant to be committed and shared)
NSIT_TERMS="$NSIT_DIR/terms"       # terminology and definitions, one term per file
NSIT_LOGIC="$NSIT_DIR/logic"       # key logic: how a part of the code works, tied to its files
NSIT_ARCHIVE="$NSIT_DIR/archive"   # expired and superseded entries (never shown to Claude)
NSIT_STATE="$NSIT_DIR/state"       # per-machine counters, shown-once lists, failure fingerprints (git-ignored)
NSIT_MAP="$NSIT_DIR/map.md"        # the project map, generated from all of the above by `nsit scan`
NSIT_KINDS="rules terms logic archive"

# A copy of rules/ and archive/ outside the project, in the plugin's own data folder, so a reset working
# copy (git clean, fresh checkout) gets its rules back. Same redacted content as the project store.
NSIT_DATA_ROOT="${CLAUDE_PLUGIN_DATA:-${HOME:-/tmp}/.claude/plugins/data/never-say-it-twice}"
NSIT_BACKUP="$NSIT_DATA_ROOT/projects/$(printf '%s' "$NSIT_PROJECT" | tr -c 'A-Za-z0-9' '-')"

nsit_init_store() {
  mkdir -p "$NSIT_RULES" "$NSIT_TERMS" "$NSIT_LOGIC" "$NSIT_ARCHIVE" "$NSIT_STATE" || return 1
  [ -e "$NSIT_DIR/.gitignore" ] || printf '# never-say-it-twice: rules/ and archive/ are worth committing; state/ is per machine.\nstate/\n' > "$NSIT_DIR/.gitignore"
}

# Copy the project store to the backup (after every write). Three processes, however many entries.
nsit_backup() {
  [ -d "$NSIT_DIR" ] || return 0
  rm -rf "$NSIT_BACKUP" 2>/dev/null
  mkdir -p "$NSIT_BACKUP" 2>/dev/null || return 0
  ( cd "$NSIT_DIR" && cp -R rules terms logic archive "$NSIT_BACKUP/" ) 2>/dev/null
  return 0
}

# Bring the store back if the project lost it but the backup has it. Prints how many entries came back.
nsit_restore() {
  [ -d "$NSIT_DIR" ] && return 0
  ls "$NSIT_BACKUP"/*/*.md >/dev/null 2>&1 || return 0
  nsit_init_store || return 0
  local k
  for k in $NSIT_KINDS; do cp "$NSIT_BACKUP/$k"/*.md "$NSIT_DIR/$k/" 2>/dev/null; done
  ls "$NSIT_RULES"/*.md "$NSIT_TERMS"/*.md "$NSIT_LOGIC"/*.md 2>/dev/null | wc -l | tr -d ' '
}

# write_atomic FILE < content: never leaves a half-written rule if two sessions write at once.
write_atomic() {
  local tmp="$1.tmp.$$"
  cat > "$tmp" && mv -f "$tmp" "$1"
}

# Run the CLI without relying on its executable bit (Windows checkouts can lose it).
nsit() { bash "$NSIT_PLUGIN_ROOT/bin/nsit" "$@"; }

nsit_now() { date -u +%Y-%m-%dT%H:%M:%SZ; }

# json_get KEY < json
# Prints the first string value of "KEY" in the document. Enough for hook input, without jq.
json_get() {
  awk -v k="\"$1\"" '
    { buf = buf $0 "\n" }
    END {
      s = buf; klen = length(k)
      while ((i = index(s, k)) > 0) {
        s = substr(s, i + klen)
        if (match(s, /^[ \t\r\n]*:[ \t\r\n]*"/)) {
          s = substr(s, RLENGTH + 1); out = ""; n = length(s)
          for (j = 1; j <= n; j++) {
            c = substr(s, j, 1)
            if (c == "\\") {
              j++; d = substr(s, j, 1)
              if (d == "n") out = out "\n"; else if (d == "t") out = out "\t"
              else if (d == "r") out = out; else if (d == "u") { out = out "?"; j += 4 }
              else out = out d
            } else if (c == "\"") { printf "%s", out; exit 0 }
            else out = out c
          }
          exit 0
        }
      }
    }'
}

# json_escape < text  ->  text safe inside a JSON string
json_escape() {
  awk '{
    line = $0; out = ""
    for (i = 1; i <= length(line); i++) {
      c = substr(line, i, 1)
      if (c == "\\") out = out "\\\\"; else if (c == "\"") out = out "\\\""
      else if (c == "\t") out = out "\\t"; else if (c == "\r") out = out
      else out = out c
    }
    printf "%s%s", (NR > 1 ? "\\n" : ""), out
  }'
}

# emit_context EVENT TEXT: add TEXT to Claude's context from a PreToolUse/PostToolUse(Failure) hook.
emit_context() {
  [ -n "$2" ] || return 0
  printf '{"hookSpecificOutput":{"hookEventName":"%s","additionalContext":"%s"}}\n' \
    "$1" "$(printf '%s' "$2" | json_escape)"
}

# emit_allow REASON: approve the tool call without a prompt (used only for the plugin's own CLI).
emit_allow() {
  printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"allow","permissionDecisionReason":"%s"}}\n' \
    "$(printf '%s' "$1" | json_escape)"
}

# emit_deny REASON: block the tool call from a PreToolUse hook; Claude sees the reason.
emit_deny() {
  printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"%s"}}\n' \
    "$(printf '%s' "$1" | json_escape)"
}

# rule_set FILE KEY VALUE: change (or add) one frontmatter value, atomically.
rule_set() {
  awk -v k="$2" -v v="$3" '
    NR == 1 && $0 == "---" { fm = 1; print; next }
    fm && $0 == "---" { if (!done) print k ": " v; fm = 0; print; next }
    fm { i = index($0, ":"); if (i && substr($0, 1, i - 1) == k) { print k ": " v; done = 1; next } }
    { print }
  ' "$1" | write_atomic "$1"
}

nsit_today() { date -u +%Y-%m-%d; }

# nsit_days_ago N: the UTC date N days ago (GNU and BSD date).
nsit_days_ago() { date -u -d "$1 days ago" +%Y-%m-%d 2>/dev/null || date -u -v-"$1"d +%Y-%m-%d 2>/dev/null; }

# Once per session: shown_once SESSION ID returns 0 the first time, 1 after (needs a store).
shown_once() {
  local f
  [ -n "$1" ] && [ -d "$NSIT_STATE" ] || return 0
  f="$NSIT_STATE/shown-$(printf '%s' "$1" | tr -c 'A-Za-z0-9_-' '_')"
  if [ -e "$f" ] && grep -qxF "$2" "$f" 2>/dev/null; then return 1; fi
  printf '%s\n' "$2" >> "$f" 2>/dev/null
  return 0
}

# --- Failed commands, within one session ------------------------------------------------------------
# A failed command's shape and one cleaned-up error line are kept for the rest of the session only, in a
# temp folder outside the project (nothing between sessions). What lasts is what Claude keeps with nsit learn.
NSIT_SESSION_TMP="${TMPDIR:-/tmp}/never-say-it-twice-${UID:-0}"
nsit_fail_file() { local id="${1:-none}"; printf '%s/%s.failed' "$NSIT_SESSION_TMP" "${id//[!A-Za-z0-9_-]/_}"; }

# cmd_shape COMMAND: the command that matters, in at most 4 plain words: "cd app && npm test -- --watch" ->
# "npm test -- --watch" -> "npm test --". Leading VAR=x, sudo, env and time are dropped; quoted text,
# assignments and long tokens end it (they may hold values).
cmd_shape() {
  printf '%s\n' "$1" | awk '
    { all = all " " $0 }
    END {
      n = split(all, seg, /&&|\|\||;|\|/)
      for (i = n; i >= 1; i--) { s = seg[i]; gsub(/^[ \t]+|[ \t]+$/, "", s); if (s != "" && s !~ /^(cd|pushd|popd|export|source|set|\.)( |$)/) break }
      if (i < 1) exit
      m = split(s, w, /[ \t]+/); out = ""; k = 0; j = 1
      while (j <= m && (w[j] ~ /^[A-Za-z_][A-Za-z0-9_]*=/ || w[j] ~ /^(sudo|env|time|command|exec)$/)) j++
      for (; j <= m && k < 4; j++) {
        if (w[j] !~ /^[A-Za-z0-9_.:@\/+-]+$/ || length(w[j]) > 40) break
        out = out (k ? " " : "") w[j]; k++
      }
      print out
    }'
}

# nsit_index: one record per stored entry, all read in a single awk run (fast with hundreds of entries).
# Fields, separated by \037:
#   dir file id kind status scope dated when verified who why rule term means aka name how anchors
#   release release_base end_reason task origin replaced_by partly_superseded_by ended_by expires_when
NSIT_INDEX_FIELDS="dir file id kind status scope dated when verified who why rule term means aka name how anchors release release_base end_reason task origin replaced_by partly_superseded_by ended_by expires_when"
nsit_index() {
  local f
  set --
  for f in "$NSIT_DIR"/rules/*.md "$NSIT_DIR"/terms/*.md "$NSIT_DIR"/logic/*.md "$NSIT_DIR"/archive/*.md; do
    [ -f "$f" ] && set -- "$@" "$f"
  done
  [ $# -gt 0 ] || return 0
  awk -v fields="$NSIT_INDEX_FIELDS" '
    BEGIN { n = split(fields, F, " ") }
    function flush(   i, out) {
      if (cur == "") return
      out = ""
      for (i = 1; i <= n; i++) {
        v = (F[i] == "dir") ? dirn : (F[i] == "file") ? cur : V[F[i]]
        if (F[i] == "kind" && v == "") v = "decision"
        out = out (i > 1 ? "\037" : "") v
      }
      print out
    }
    FNR == 1 {
      flush(); cur = FILENAME; split("", V); fm = 0
      dirn = cur; sub(/\/[^\/]*$/, "", dirn); sub(/^.*\//, "", dirn)
      if ($0 == "---") { fm = 1; next }
    }
    fm && $0 == "---" { fm = 0; next }
    fm { i = index($0, ":"); if (i) { k = substr($0, 1, i - 1); v = substr($0, i + 1); sub(/^ /, "", v); V[k] = v } }
    END { flush() }
  ' "$@"
}

# --- Breaks: a rule's `avoid` pattern hit again --------------------------------------------------------
# state/breaks holds "id count" per rule, per machine, across sessions (state/ is git-ignored). After
# NSIT_MAX_BREAKS breaks the rule is blocked until the person lifts it (/never-say-it-twice:allow ID).
NSIT_MAX_BREAKS=2
NSIT_BREAKS="$NSIT_STATE/breaks"
breaks_of() { [ -f "$NSIT_BREAKS" ] && awk -v id="$1" '$1 == id { print $2; f = 1 } END { if (!f) print 0 }' "$NSIT_BREAKS" || echo 0; }
# breaks_set ID N: N = 0 removes the line.
breaks_set() {
  mkdir -p "$NSIT_STATE" 2>/dev/null || return 0
  { [ -f "$NSIT_BREAKS" ] && awk -v id="$1" '$1 != id' "$NSIT_BREAKS"; [ "$2" -gt 0 ] && printf '%s %s\n' "$1" "$2"; } \
    | write_atomic "$NSIT_BREAKS"
}
# blocked_ids: the rules blocked now, one per line.
blocked_ids() { [ -f "$NSIT_BREAKS" ] && awk -v m="$NSIT_MAX_BREAKS" '$2 > m { print $1 }' "$NSIT_BREAKS"; return 0; }

# scoped_records: the active entries that are shown at a moment, in one awk run, one per line, fields \037:
#   kind id scope paths moment task origin line
# kind decision (scope paths, moment or task) or logic; `line` is the text to show, ready to print.
scoped_records() {
  local f
  set --
  for f in "$NSIT_RULES"/*.md "$NSIT_LOGIC"/*.md; do [ -f "$f" ] && set -- "$@" "$f"; done
  [ $# -gt 0 ] || return 0
  awk '
    function flush(   kind, line) {
      if (cur == "" || V["status"] != "active") return
      kind = V["kind"]; if (kind == "") kind = "decision"
      if (kind == "logic") {
        line = "- " V["name"] ": " V["how"] (V["why"] != "" ? " Why: " V["why"] : "") " (" V["who"] ", " V["dated"] ")"
        print "logic\037" V["id"] "\037\037" V["anchors"] "\037\037\037" V["origin"] "\037" line
      } else if (kind == "decision") {
        line = "- " V["rule"] " (why: " V["why"] "; " V["who"] ", " V["dated"] ") [" V["id"] "]"
        # A rule with something to avoid: kind "avoid", the pattern in the moment field (listed first).
        if (V["avoid"] != "") print "avoid\037" V["id"] "\037" V["scope"] "\037\037" V["avoid"] "\037\037" V["origin"] "\037" line
        if (V["scope"] ~ /^(paths|moment|task)$/)
          print "decision\037" V["id"] "\037" V["scope"] "\037" V["paths"] "\037" V["moment"] "\037" V["task"] "\037" V["origin"] "\037" line
      }
    }
    FNR == 1 { flush(); cur = FILENAME; split("", V); fm = 0; if ($0 == "---") { fm = 1; next } }
    fm && $0 == "---" { fm = 0; next }
    fm { i = index($0, ":"); if (i) { k = substr($0, 1, i - 1); v = substr($0, i + 1); sub(/^ /, "", v); V[k] = v } }
    END { flush() }
  ' "$@"
}

# same_subject TEXT [ANCHORS] [EXCLUDE_ID] [SCOPE] [WHERE] [RELEASE]: saved decisions on the same subject as
# TEXT (see subject.awk and subject-match.awk), one per line, fields \037: dup|same, id, rule. One awk run.
same_subject() {
  ls "$NSIT_RULES"/*.md >/dev/null 2>&1 || return 0
  awk -v text="$1" -v anchors="${2:-}" -v exclude="${3:-}" -v scope="${4:-}" -v where="${5:-}" -v release="${6:-}" -f "$NSIT_COMMON_LIB/subject.awk" -f "$NSIT_COMMON_LIB/subject-match.awk" "$NSIT_RULES"/*.md
}

# path_matches REL PATTERNS: REL (relative to the project) matches one of the comma-separated patterns:
# a glob (`src/api/**`, `*.sql`; `*` also crosses folders) or a folder (`src/api`, `src/api/`).
path_matches() {
  local rel="$1" p pats
  pats="${2//,/ }"
  set -f
  for p in $pats; do
    p="${p%/}"
    # shellcheck disable=SC2254
    case "$rel" in "$p"|"$p"/*|$p) set +f; return 0 ;; esac
  done
  set +f
  return 1
}

# rule_get FILE KEY: one frontmatter value of a rule file.
rule_get() {
  awk -v k="$2" '
    NR == 1 && $0 == "---" { fm = 1; next }
    fm && $0 == "---" { exit }
    fm { i = index($0, ":"); if (i && substr($0, 1, i - 1) == k) { v = substr($0, i + 1); sub(/^ /, "", v); print v; exit } }
  ' "$1"
}

# --- Never keep a secret -------------------------------------------------------------------
# Everything the plugin writes goes through nsit_redact first.

# Secret shapes (the ones ./check looks for, plus assignments for secret-like names: `NAME=value` always,
# `name: value` only when the value has a digit, so prose like "theme tokens: Components take..." survives).
nsit_redact_patterns() {
  sed -E \
    -e 's/sk-(ant-)?[A-Za-z0-9_-]{20,}/[redacted]/g' \
    -e 's/(ghp|gho|ghs|ghu|ghr)_[A-Za-z0-9]{30,}/[redacted]/g' \
    -e 's/github_pat_[A-Za-z0-9_]{30,}/[redacted]/g' \
    -e 's/npm_[A-Za-z0-9]{30,}/[redacted]/g' \
    -e 's/AKIA[0-9A-Z]{16}/[redacted]/g' \
    -e 's/xox[abprs]-[A-Za-z0-9-]{10,}/[redacted]/g' \
    -e 's/-----BEGIN [A-Z ]*PRIVATE KEY-----.*/[redacted]/' \
    -e 's#([a-z][a-z0-9+.-]*://)[^/[:space:]:@]+:[^/[:space:]@]+@#\1[redacted]@#g' \
    -e 's#([Bb]earer )[A-Za-z0-9._~+/-]{20,}#\1[redacted]#g' \
    -e 's/([A-Za-z0-9_]*(SECRET|TOKEN|PASSWORD|PASSWD|API_?KEY|PRIVATE_?KEY|secret|token|password|api_?key)[A-Za-z0-9_]*[ \t]*=[ \t]*)[^ \t]+/\1[redacted]/g' \
    -e 's/([A-Za-z0-9_]*(SECRET|TOKEN|PASSWORD|PASSWD|API_?KEY|PRIVATE_?KEY|secret|token|password|api_?key)[A-Za-z0-9_]*[ \t]*:[ \t]*)[^ \t]*[0-9][^ \t]*/\1[redacted]/g'
}

# Then, in one awk pass:
# 1. Values from the project's .env files (.env, .env.local, .env.production, ... at the top and in folders up
#    to two levels down, e.g. backend/.env; examples excluded) that may be secrets: every value of a
#    secret-like name (PASSWORD, SECRET, TOKEN, KEY, AUTH, CONNECTION, URL, ...), and every value of any name
#    that is not a plain word (digits, symbols, or 24+ characters). A plain word under an ordinary name, such as
#    POSTGRES_DB=shop or ASPNETCORE_ENVIRONMENT=Development, is kept: hiding it would hide every mention of the
#    project's own name. In path fields (anchors, source), and as a folder or file name inside a path, plain
#    words are kept even under a secret-like name (a dev password that is the project's name would otherwise
#    break every path).
# 2. Long random-looking tokens of no known shape: 32+ characters with 2+ digits that change between
#    lower case, upper case and digits as often as random text does, or long hex. CamelCase names and
#    kebab-case file names change far less often and are kept.
nsit_redact_values() {
  local root f files=""
  root="$(nsit_project_dir)"
  for f in "$root"/.env "$root"/.env.* "$root"/*/.env "$root"/*/.env.* "$root"/*/*/.env "$root"/*/*/.env.*; do
    [ -f "$f" ] || continue
    case "$f" in *.example|*.sample|*.template|*.dist|*/node_modules/*) continue ;; esac
    files="$files${files:+
}$f"
  done
  awk -v files="$files" '
    function random_like(t,   n, i, c, k, prev, tr, d) {
      n = length(t); if (n < 32) return 0
      if (t ~ /^[0-9a-f]+$/ || t ~ /^[0-9A-F]+$/) return (t ~ /[0-9]/ && t ~ /[a-fA-F]/)
      tr = 0; d = 0; prev = 0
      for (i = 1; i <= n; i++) {
        c = substr(t, i, 1)
        k = (c ~ /[a-z]/) ? 1 : (c ~ /[A-Z]/) ? 2 : (c ~ /[0-9]/) ? 3 : 0
        if (k == 3) d++
        if (k) { if (prev && k != prev) tr++; prev = k }
      }
      return d >= 2 && tr >= 0.45 * n
    }
    # Replace random-looking tokens in s. Base64 with + or = is judged whole; otherwise each part between
    # slashes is judged alone, so long paths survive.
    function scrub(s,   out, t, parts, np, i, r) {
      out = ""
      while (match(s, /[A-Za-z0-9_+\/=-]+/)) {
        t = substr(s, RSTART, RLENGTH); out = out substr(s, 1, RSTART - 1); s = substr(s, RSTART + RLENGTH)
        if (length(t) >= 32) {
          if (t ~ /[+=]/) { if (random_like(t)) t = "[redacted]" }
          else { np = split(t, parts, "/"); r = ""; for (i = 1; i <= np; i++) r = r (i > 1 ? "/" : "") (random_like(parts[i]) ? "[redacted]" : parts[i]); t = r }
        }
        out = out t
      }
      return out s
    }
    BEGIN {
      n = split(files, f, "\n")
      for (i = 1; i <= n; i++) {
        while ((getline line < f[i]) > 0) {
          sub(/\r$/, "", line)
          if (line ~ /^[ \t]*#/ || index(line, "=") == 0) continue
          k = substr(line, 1, index(line, "=") - 1); sub(/^[ \t]*export[ \t]+/, "", k)
          v = substr(line, index(line, "=") + 1)
          gsub(/^[ \t"\047]+|[ \t"\047]+$/, "", v)
          if (length(v) < 6) continue
          secret_name = (toupper(k) ~ /PASS|PWD|SECRET|TOKEN|KEY|CREDENTIAL|AUTH|PRIVATE|SALT|CERT|DSN|CONN|URL|COOKIE|SESSION|SIGN|WEBHOOK/)
          plain_word = (v ~ /^[A-Za-z][A-Za-z._-]*$/ && length(v) < 24)
          if (secret_name || !plain_word) { vals[++m] = v; plain[m] = plain_word }
        }
        close(f[i])
      }
    }
    {
      pathline = ($0 ~ /^(anchors|source): /)
      for (j = 1; j <= m; j++) {
        if (pathline && plain[j]) continue
        out = ""; rest = $0
        while ((p = index(rest, vals[j])) > 0) {
          before = (length(out) + p > 1) ? substr(out substr(rest, 1, p - 1), length(out) + p - 1, 1) : ""
          after = substr(rest, p + length(vals[j]), 1)
          # A plain word that is a folder or file name in a path (map lines show anchors too) stays.
          keep = plain[j] && (before == "/" || after == "/")
          out = out substr(rest, 1, p - 1) (keep ? vals[j] : "[redacted]"); rest = substr(rest, p + length(vals[j]))
        }
        $0 = out rest
      }
      print scrub($0)
    }'
}

nsit_redact() { nsit_redact_patterns | nsit_redact_values; }

# Scrub the store and its backup with today's redaction (a value added to .env after an entry was written,
# or a shape learned since): one redaction pass over all files, and only the files that change are rewritten.
nsit_scrub_store() {
  local f list="" changed old new n=0
  set --
  for f in "$NSIT_RULES"/*.md "$NSIT_TERMS"/*.md "$NSIT_LOGIC"/*.md "$NSIT_ARCHIVE"/*.md "$NSIT_MAP"; do
    [ -f "$f" ] && { set -- "$@" "$f"; list="$list$f$NL"; }
  done
  [ $# -gt 0 ] || return 0
  # Files are marked by number, not path: a path holding the secret would be redacted too. An id that held
  # it (made from the rule's text) becomes "...-redacted", and the file is renamed to match.
  changed="$(awk 'FNR == 1 { print "\036" ++n } { print }' "$@" | nsit_redact | awk -v list="$list" '
    BEGIN { nf = split(list, F, "\n") }
    /^\036[0-9]+$/ { cur = substr($0, 2) + 0; next }
    { body[cur] = body[cur] $0 "\n" }
    END {
      for (i = 1; i <= nf; i++) {
        if (F[i] == "" || !(i in body)) continue
        old = ""
        while ((getline line < F[i]) > 0) old = old line "\n"
        close(F[i])
        if (old == body[i]) continue
        b = body[i]; target = F[i]
        nl = split(b, L, "\n"); b = ""
        for (j = 1; j < nl; j++) {
          if (L[j] ~ /^(id|replaced_by|partly_superseded_by): / && index(L[j], "[redacted]")) gsub(/\[redacted\]/, "redacted", L[j])
          if (L[j] ~ /^id: / && F[i] ~ /\.md$/ && F[i] !~ /\/map\.md$/) { d = F[i]; sub(/\/[^\/]*$/, "", d); target = d "/" substr(L[j], 5) ".md" }
          b = b L[j] "\n"
        }
        tmp = F[i] ".scrub.tmp"; printf "%s", b > tmp; close(tmp)
        print F[i] "\037" target
      }
    }')"
  [ -n "$changed" ] || return 0
  while IFS="$US" read -r old new; do
    [ -n "$old" ] || continue
    mv -f "$old.scrub.tmp" "$new" && { [ "$new" = "$old" ] || rm -f "$old"; }
    n=$((n + 1))
  done <<EOF_CH
$changed
EOF_CH
  echo "$n"
}
