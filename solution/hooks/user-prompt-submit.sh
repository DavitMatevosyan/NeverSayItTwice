#!/usr/bin/env bash
# UserPromptSubmit: notice decisions and corrections said in passing, and bring up task-scoped rules.
# Plain stdout here is added to Claude's context.
# Jobs: 1 remember, 3 only where it belongs, 5 clean (supersede, don't append), 6 broken again.
set -u
. "$(dirname "$0")/../lib/common.sh"
prompt="$(json_get prompt)"
[ -n "$prompt" ] || exit 0

# Wording that usually carries a decision, a rule with an end, or a correction.
decision_re="(^|[^a-z])(let'?s|we (agreed|decided|use)|from now on|going forward|don'?t|do not|never|always|until|instead of|stop|remember|i told you)([^a-z]|$)"

if printf '%s' "$prompt" | tr '[:upper:]' '[:lower:]' | grep -Eq "$decision_re"; then
  cat <<'MSG'
never-say-it-twice: this message may hold a project decision, a rule with an end date, or a correction.
If it does, keep it with the remember skill (nsit add: rule, why, who, scope, expiry). If it changes or
repeats an existing rule (see `nsit list`), update that rule instead of adding another. Never store secret values.
MSG
fi

# TODO(job 3): print active rules with scope "task" whose keywords appear in the prompt.
# TODO(job 6): if this is a correction of a rule that was broken again, ask Claude to add an `avoid` pattern.
exit 0
