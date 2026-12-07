#!/usr/bin/env bash
# PostToolUse (Bash): a command just worked. If a similar one failed earlier, ask Claude to keep what it learned.
# Job: 4 learn from what went wrong.
set -u
. "$(dirname "$0")/../lib/common.sh"
cat >/dev/null
# TODO(job 4): compare with recent failure fingerprints in state/; on a match emit_context PostToolUse:
#              "This worked after <failed command> failed. Keep it with nsit learn."
exit 0
