#!/usr/bin/env bash
# UserPromptSubmit: notice decisions and corrections said in passing, and bring up task-scoped rules.
# Plain stdout here is added to Claude's context.
# Jobs: 1 remember, 3 only where it belongs, 5 clean (supersede, don't append), 6 broken again.
set -u
. "$(dirname "$0")/../lib/common.sh"
input="$(cat)"
prompt="$(printf '%s' "$input" | json_get prompt)"
session="$(printf '%s' "$input" | json_get session_id)"
[ -n "$prompt" ] || exit 0

# Wording that usually carries a decision, a rule with an end, or a correction.
decision_re="(^|[^a-z])(let'?s|we (agreed|decided|use)|from now on|going forward|don'?t|do not|never|always|until|instead of|stop|remember|i told you)([^a-z]|$)"

if printf '%s' "$prompt" | tr '[:upper:]' '[:lower:]' | grep -Eq "$decision_re"; then
  cat <<'MSG'
never-say-it-twice: this message may hold a project decision, a rule with an end date, or a correction.
If it does, keep it with the remember skill (nsit add: rule, why, who, scope, expiry). If it changes or
repeats an existing rule (see `nsit list`), update that rule instead of adding another. Never store secret values.
MSG
  # Decisions already saved on this subject: the message may change one ("we switched to pnpm" after "use npm").
  same="$(same_subject "$prompt" | head -3 | awk -F "$US" '{ print "- " $3 " [" $2 "]" }')"
  if [ -n "$same" ]; then
    printf 'Already decided on this subject (if the message changes it: nsit supersede <id> --rule ... --why ...):\n%s\n' "$same"
  fi
fi

# Project terms the prompt uses: give their meaning, once per session. One awk pass over all term files,
# so a long glossary stays fast. A name matches as a whole word, case ignored.
if ls "$NSIT_TERMS"/*.md >/dev/null 2>&1; then
  defs=""
  while IFS="$(printf '\t')" read -r id line; do
    [ -n "$id" ] || continue
    shown_once "$session" "$id" && defs="$defs$line
"
  done <<EOF_TERMS
$(PROMPT="$prompt" awk '
  function word(c) { return c ~ /[a-z0-9_]/ }
  function uses(text, name,   p, rest, off, before, after) {
    rest = text; off = 0
    while ((p = index(rest, name)) > 0) {
      before = (off + p > 1) ? substr(text, off + p - 1, 1) : " "
      after = substr(text, off + p + length(name), 1)
      if (after == "s") after = substr(text, off + p + length(name) + 1, 1)   # plural: tenants
      if (!word(before) && !word(after)) return 1
      off += p; rest = substr(rest, p + 1)
    }
    return 0
  }
  function flush(   n, i, nm, a) {
    if (id == "" || status != "active") return
    n = split(term "," aka, a, ",")
    for (i = 1; i <= n; i++) {
      nm = tolower(a[i]); gsub(/^[ \t]+|[ \t]+$/, "", nm)
      if (nm != "" && uses(text, nm)) { print id "\t- " term ": " means " (" who ", " dated ")"; return }
    }
  }
  function val(line) { sub(/^[^:]*:[ ]?/, "", line); return line }
  BEGIN { text = tolower(ENVIRON["PROMPT"]) }
  FNR == 1 { flush(); id = term = aka = means = who = dated = status = ""; fm = 0 }
  FNR == 1 && $0 == "---" { fm = 1; next }
  fm && $0 == "---" { fm = 0; next }
  fm && /^id:/ { id = val($0) }
  fm && /^term:/ { term = val($0) }
  fm && /^aka:/ { aka = val($0) }
  fm && /^means:/ { means = val($0) }
  fm && /^who:/ { who = val($0) }
  fm && /^dated:/ { dated = val($0) }
  fm && /^status:/ { status = val($0) }
  END { flush() }
' "$NSIT_TERMS"/*.md)
EOF_TERMS
  [ -z "$defs" ] || printf 'never-say-it-twice: project terms in this message, as this project uses them:\n%s' "$defs"
fi

# Decisions for the kind of task this prompt is about (scope "task", keywords in `task`), once per session.
# A rule saved in a session needs one of its keywords; a decision read from an ADR (keywords taken from its
# title) needs two, so a common word like "backend" alone doesn't pull in every ADR. At most 3 per prompt,
# the best matches first.
if ls "$NSIT_RULES"/*.md >/dev/null 2>&1; then
  picked="" n=0
  while IFS="$US" read -r hits id line; do
    [ -n "$id" ] || continue
    [ "$n" -lt 3 ] || break
    shown_once "$session" "$id" || continue
    picked="$picked$line$NL"; n=$((n + 1))
  done <<EOF_TASK
$(PROMPT="$prompt" awk '
  function word(c) { return c ~ /[a-z0-9_]/ }
  function uses(text, name,   p, rest, off, before, after) {
    rest = text; off = 0
    while ((p = index(rest, name)) > 0) {
      before = (off + p > 1) ? substr(text, off + p - 1, 1) : " "
      after = substr(text, off + p + length(name), 1)
      if (after == "s") after = substr(text, off + p + length(name) + 1, 1)
      if (!word(before) && !word(after)) return 1
      off += p; rest = substr(rest, p + 1)
    }
    return 0
  }
  function flush(   n, i, k, a, hits, need) {
    if (cur == "" || V["status"] != "active" || V["scope"] != "task" || V["task"] == "") return
    n = split(V["task"], a, ","); hits = 0; k = 0
    for (i = 1; i <= n; i++) { gsub(/^[ \t]+|[ \t]+$/, "", a[i]); a[i] = tolower(a[i]); if (a[i] == "") continue; k++; if (uses(text, a[i])) hits++ }
    need = (V["origin"] == "scan" && k > 1) ? 2 : 1
    if (hits >= need) print hits "\037" V["id"] "\037- " V["rule"] " (why: " V["why"] "; " V["who"] ", " V["dated"] ") [" V["id"] "]"
  }
  BEGIN { text = tolower(ENVIRON["PROMPT"]) }
  FNR == 1 { flush(); cur = FILENAME; split("", V); fm = 0; if ($0 == "---") { fm = 1; next } }
  fm && $0 == "---" { fm = 0; next }
  fm { i = index($0, ":"); if (i) { k = substr($0, 1, i - 1); v = substr($0, i + 1); sub(/^ /, "", v); V[k] = v } }
  END { flush() }
' "$NSIT_RULES"/*.md | sort -t "$US" -k1,1nr)
EOF_TASK
  [ -z "$picked" ] || printf 'never-say-it-twice: decisions this project made for this kind of task:\n%s' "$picked"
fi
# TODO(job 6): if this is a correction of a rule that was broken again, ask Claude to add an `avoid` pattern.
exit 0
