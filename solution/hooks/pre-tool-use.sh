#!/usr/bin/env bash
# PreToolUse (Bash, Read, Edit, Write, ...): show the rules for this file or command, and block repeat breaks.
# Jobs: 3 only where it belongs, 4 known failures, 6 stop a rule being broken again.
set -u
. "$(dirname "$0")/../lib/common.sh"
input="$(cat)"

tool="$(printf '%s' "$input" | json_get tool_name)"
case "$tool" in
  Bash) target="$(printf '%s' "$input" | json_get command)" ;;
  NotebookEdit) target="$(printf '%s' "$input" | json_get notebook_path)" ;;
  *) target="$(printf '%s' "$input" | json_get file_path)" ;;
esac
[ -n "$target" ] || exit 0

# The plugin's own CLI must work without a permission prompt (headless runs have nobody to answer one).
# Only a single plain `nsit ...` command: no pipes, redirects, substitutions, chaining or newlines.
if [ "$tool" = "Bash" ]; then
  case "$target" in
    nsit|"nsit "*)
      if ! printf '%s' "$target" | grep -q '[;&|`$<>\\]' && [ "$(printf '%s\n' "$target" | wc -l | tr -d ' ')" = 1 ]; then
        emit_allow "never-say-it-twice: reading or writing its own rule store"
        exit 0
      fi ;;
  esac
fi

[ -d "$NSIT_DIR" ] || exit 0
session="$(printf '%s' "$input" | json_get session_id)"

rel="${target#"$NSIT_PROJECT"/}"

# The command's parts: "cd x && git push" also counts as "git push".
segments=""
if [ "$tool" = "Bash" ]; then
  segments="$(printf '%s\n' "$target" | sed -E 's/(&&|\|\||;|\|)/\
/g' | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//')"
fi

# moment_matches MOMENT: "Bash(git push*)" against the command (any part), "Edit(src/gen/**)" against the
# file of that tool, a bare "git push*" against the command.
moment_matches() {
  local m="$1" want pat seg
  case "$m" in
    *"("*")") want="${m%%(*}"; pat="${m#*(}"; pat="${pat%)}" ;;
    *) want="Bash"; pat="$m" ;;
  esac
  case "$want" in
    Bash) [ "$tool" = Bash ] || return 1
      while IFS= read -r seg; do
        # shellcheck disable=SC2254
        case "$seg" in $pat) return 0 ;; esac
      done <<EOF_SEG
$segments
EOF_SEG
      return 1 ;;
    *) [ "$tool" != Bash ] || return 1
       # "Edit(...)" also covers Write and MultiEdit: all three change the file.
       if [ "$want" != "$tool" ]; then
         [ "$want" = Edit ] && { [ "$tool" = Write ] || [ "$tool" = MultiEdit ]; } || return 1
       fi
       path_matches "$rel" "$pat" ;;
  esac
}

# avoid_matches PATTERN: does this call do what a rule says to avoid? "Bash(...)" / "Edit(...)" as for moments;
# a bare pattern is a command ("npm test" also matches "npm test -- --watch" and "cd web && npm test") for
# Bash, and a path glob ("src/gen/**") for file tools.
avoid_matches() {
  local p="$1" seg
  case "$p" in *"("*")") moment_matches "$p"; return ;; esac
  if [ "$tool" = Bash ]; then
    while IFS= read -r seg; do
      # shellcheck disable=SC2254
      case "$seg" in "$p"|"$p "*|$p) return 0 ;; esac
    done <<EOF_SEG
$segments
EOF_SEG
    return 1
  fi
  [ "$tool" != Read ] || return 1   # reading a file breaks nothing
  path_matches "$rel" "$p"
}

# Only the person lifts a block: while a rule is blocked, Claude may not change the break counters or
# that rule's file (the store's own CLI refuses to retire it too).
blocked="$(blocked_ids)"
if [ -n "$blocked" ]; then
  guard=""
  case "$target" in *.claude/nsit/state*|*nsit/state/breaks*) guard="the plugin's break counters" ;; esac
  while IFS= read -r b; do
    [ -n "$b" ] || continue
    case "$target" in *".claude/nsit/rules/$b.md"*|*"rules/$b.md"*) guard="the blocked rule $b" ;; esac
  done <<EOF_B
$blocked
EOF_B
  if [ -n "$guard" ] && [ "$tool" != Read ]; then
    emit_deny "never-say-it-twice: $guard can only be changed by the person, while a rule is blocked. Ask them: they lift a block with /never-say-it-twice:allow <id>."
    exit 0
  fi
fi

# Rules for this file or command, and key logic for this file: each shown once per session.
# A rule whose `avoid` pattern this call matches counts a break: a reminder twice, then a block.
rules="" notes="" avoided="$NL"
while IFS="$US" read -r kind id scope paths moment task origin line; do
  [ -n "$id" ] || continue
  if [ "$kind" = avoid ]; then
    avoid_matches "$moment" || continue
    n=$(( $(breaks_of "$id") + 1 ))
    breaks_set "$id" "$n"
    if [ "$n" -gt "$NSIT_MAX_BREAKS" ]; then
      emit_deny "never-say-it-twice: blocked. This would break a rule the project agreed, already broken $((n - 1)) times:$NL$line${NL}Do it another way. If the rule is wrong or this case is an exception, ask the person: only they can lift the block (/never-say-it-twice:allow $id) or change the rule."
      exit 0
    fi
    rules="$rules$line (this breaks it: $n of $NSIT_MAX_BREAKS before it is blocked; do it another way unless the person says otherwise)$NL"
    avoided="$avoided$id$NL"
    continue
  fi
  case "$avoided" in *"$NL$id$NL"*) continue ;; esac
  hit=""
  case "$kind/$scope" in
    logic/*) [ "$tool" != Bash ] && path_matches "$rel" "$paths" && hit=1 ;;
    decision/paths) [ "$tool" != Bash ] && path_matches "$rel" "$paths" && hit=1 ;;
    decision/moment) moment_matches "$moment" && hit=1 ;;
  esac
  [ -n "$hit" ] || continue
  shown_once "$session" "$id" || continue
  if [ "$kind" = logic ]; then notes="$notes$line$NL"; else rules="$rules$line$NL"; fi
done <<EOF_REC
$(scoped_records)
EOF_REC

out=""
if [ -n "$rules" ]; then
  if [ "$tool" = Bash ]; then what="this command"; else what="$rel"; fi
  out="never-say-it-twice: rules this project agreed for $what:$NL$rules"
fi
[ -z "$notes" ] || out="$out${out:+$NL}never-say-it-twice: key logic for $rel, as recorded for this project:$NL$notes"
[ -z "$out" ] || emit_context PreToolUse "$(printf '%s' "$out" | cut -c1-600 | head -40)"

exit 0
