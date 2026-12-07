# shellcheck shell=bash
# Shared helpers for the never-say-it-twice hooks and the nsit CLI.
# Plain bash 3.2 (the macOS default) and POSIX tools only: no jq, Node or Python. No network calls.

# Where the plugin lives, and where the project's store lives.
NSIT_PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"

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
NSIT_RULES="$NSIT_DIR/rules"       # active rules, one file each (meant to be committed and shared)
NSIT_ARCHIVE="$NSIT_DIR/archive"   # expired and superseded rules (never shown to Claude)
NSIT_STATE="$NSIT_DIR/state"       # per-machine counters and failure fingerprints (git-ignored)

# A copy of rules/ and archive/ outside the project, in the plugin's own data folder, so a reset working
# copy (git clean, fresh checkout) gets its rules back. Same redacted content as the project store.
NSIT_DATA_ROOT="${CLAUDE_PLUGIN_DATA:-${HOME:-/tmp}/.claude/plugins/data/never-say-it-twice}"
NSIT_BACKUP="$NSIT_DATA_ROOT/projects/$(printf '%s' "$NSIT_PROJECT" | tr -c 'A-Za-z0-9' '-')"

nsit_init_store() {
  mkdir -p "$NSIT_RULES" "$NSIT_ARCHIVE" "$NSIT_STATE" || return 1
  [ -e "$NSIT_DIR/.gitignore" ] || printf '# never-say-it-twice: rules/ and archive/ are worth committing; state/ is per machine.\nstate/\n' > "$NSIT_DIR/.gitignore"
}

# Copy the project store to the backup (after every write).
nsit_backup() {
  mkdir -p "$NSIT_BACKUP/rules" "$NSIT_BACKUP/archive" 2>/dev/null || return 0
  rm -f "$NSIT_BACKUP"/rules/*.md "$NSIT_BACKUP"/archive/*.md 2>/dev/null
  cp "$NSIT_RULES"/*.md "$NSIT_BACKUP/rules/" 2>/dev/null
  cp "$NSIT_ARCHIVE"/*.md "$NSIT_BACKUP/archive/" 2>/dev/null
  return 0
}

# Bring the store back if the project lost it but the backup has it. Prints how many rules came back.
nsit_restore() {
  [ -d "$NSIT_RULES" ] && return 0
  ls "$NSIT_BACKUP"/rules/*.md >/dev/null 2>&1 || return 0
  nsit_init_store || return 0
  cp "$NSIT_BACKUP"/rules/*.md "$NSIT_RULES/" 2>/dev/null
  cp "$NSIT_BACKUP"/archive/*.md "$NSIT_ARCHIVE/" 2>/dev/null
  ls "$NSIT_RULES"/*.md 2>/dev/null | wc -l | tr -d ' '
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

# Secret shapes (the ones ./check looks for, plus NAME=value assignments for secret-like names).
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
    -e 's/([A-Za-z0-9_]*(SECRET|TOKEN|PASSWORD|PASSWD|API_?KEY|PRIVATE_?KEY|secret|token|password|api_?key)[A-Za-z0-9_]*[ \t]*[=:][ \t]*)[^ \t]+/\1[redacted]/g'
}

# Any value that appears in the project's .env files (examples excluded).
nsit_redact_env_values() {
  local root files
  root="$(nsit_project_dir)"
  files="$(ls "$root"/.env "$root"/.env.* 2>/dev/null | grep -vE '\.(example|sample|template)$' || true)"
  if [ -z "$files" ]; then cat; return; fi
  awk -v files="$files" '
    BEGIN {
      n = split(files, f, "\n")
      for (i = 1; i <= n; i++) {
        while ((getline line < f[i]) > 0) {
          if (line ~ /^[ \t]*#/ || index(line, "=") == 0) continue
          v = substr(line, index(line, "=") + 1)
          gsub(/^[ \t"\047]+|[ \t"\047\r]+$/, "", v)
          if (length(v) >= 6) vals[++m] = v
        }
        close(f[i])
      }
    }
    {
      for (j = 1; j <= m; j++) {
        out = ""; rest = $0
        while ((p = index(rest, vals[j])) > 0) { out = out substr(rest, 1, p - 1) "[redacted]"; rest = substr(rest, p + length(vals[j])) }
        $0 = out rest
      }
      print
    }'
}

# TODO(secrets): also drop long high-entropy tokens that match no known shape.
nsit_redact() { nsit_redact_patterns | nsit_redact_env_values; }
