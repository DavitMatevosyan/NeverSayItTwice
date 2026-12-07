#!/usr/bin/env bash
# PostToolUseFailure (Bash): remember that a command failed, without storing its raw output.
# Job: 4 learn from what went wrong.
set -u
. "$(dirname "$0")/../lib/common.sh"
cat >/dev/null
# TODO(job 4): store a fingerprint (command shape + one redacted error line) in state/, then
#              emit_context PostToolUseFailure: "If you find how this project really runs it, keep it with nsit learn."
exit 0
