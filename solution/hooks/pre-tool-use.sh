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

[ -d "$NSIT_RULES" ] || exit 0

# TODO(job 6): for each active rule with `avoid` matching $target: count a break in state/;
#              first time emit_context a reminder (rule, who, why); after 2 breaks emit_deny.
# TODO(job 3): collect rules with scope "paths" whose globs match $target, or scope "moment" matching
#              "$tool($target)", and emit_context PreToolUse with them (once per rule per session).
# TODO(job 4): if $target matches a known failure fingerprint, emit_context the way that works.
exit 0
