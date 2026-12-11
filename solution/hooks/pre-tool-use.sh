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

# Rules for this file or command, and key logic for this file: each shown once per session.
rules="" notes=""
while IFS="$US" read -r kind id scope paths moment task origin line; do
  [ -n "$id" ] || continue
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

# TODO(job 6): for each active rule with `avoid` matching $target: count a break in state/;
#              first time emit_context a reminder (rule, who, why); after 2 breaks emit_deny.
# TODO(job 4): if $target matches a known failure fingerprint, emit_context the way that works.
exit 0
