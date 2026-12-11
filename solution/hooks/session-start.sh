#!/usr/bin/env bash
# SessionStart: retire rules whose condition is met, flag stale ones, then bring back the project-wide rules.
# Plain stdout here is added to Claude's context (max 10,000 characters, so keep it short).
# Jobs: 1 remember (bring back), 2 stops applying, 5 clean.
set -u
. "$(dirname "$0")/../lib/common.sh"
cat >/dev/null  # hook input not needed yet

# Let `nsit`, run by Claude from any subfolder, find this project's store (CLAUDE_ENV_FILE is SessionStart-only).
if [ -n "${CLAUDE_ENV_FILE:-}" ]; then
  printf 'export NSIT_PROJECT_DIR=%q\n' "$NSIT_PROJECT" >> "$CLAUDE_ENV_FILE" 2>/dev/null || true
fi

# Working copy reset since last time? Bring the rules back from the plugin's backup.
restored="$(nsit_restore)"
[ -z "$restored" ] || echo "never-say-it-twice: restored $restored saved entries from the plugin backup; .claude/nsit/ was missing."

# In one process: read what the project already states (release, glossary, decision records), retire rules
# whose end condition (expires_when) is met, retire or start decisions tied to a release, check anchors,
# rebuild .claude/nsit/map.md, then print the digest. Writes nothing if there is nothing to keep.
# TODO(job 2): scan CLAUDE.md for backticked paths, scripts and commands that no longer exist.
# TODO(job 5): warn when CLAUDE.md is over budget or has near-duplicate lines.
nsit start
exit 0
