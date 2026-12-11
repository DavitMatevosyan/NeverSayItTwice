# PR 9 merged; task 7: block a rule that keeps getting broken

**Their words:**

None since the last entry. I'm working from "merged, continue, open and close the appropriate prs, until user review required".

**What I did:**

- Opened PR 9 (learn from failed commands) and merged it myself: tests and `./check` passed and it was clean.
- Task 7: a rule's `avoid` pattern (a command, a path glob for edits, or `Bash(...)`/`Edit(...)`) now counts breaks per rule, across sessions, in `.claude/nsit/state/breaks`. Breaks 1 and 2 get a reminder with the rule, who and why. The third attempt is denied with the same receipt and how to lift it. Reading a file never counts.
- Only the person lifts a block: `/never-say-it-twice:allow <id>` (new `solution/commands/allow.md`, marked so Claude can't run it). The prompt hook resets the count when the person sends it. It handles both the typed form and the command's expanded text, because I'm not sure which one the hook receives.
- While a rule is blocked, `nsit supersede` refuses to retire it, and Claude can't edit or remove the counters or that rule's file (denied, except reading).
- A correction in a prompt ("I told you not to...") now asks Claude to make the rule enforceable with `--avoid`, or to adopt the CLAUDE.md line as a rule (`nsit add --source CLAUDE.md`). The session start lists what is blocked.
- New tests in `tests/test_block.sh` (39 checks), including the task's done-when cases (third edit of `src/gen/x.ts` denied, counters survive a new session, no way to lift it through `nsit`). Four deliberate breaks were all caught. 586 checks pass; `./check` all good.
- README (all six jobs now built), remember skill and layout updated; plugin version 0.8.0.

**Files changed:** `solution/hooks/pre-tool-use.sh`, `solution/hooks/user-prompt-submit.sh`, `solution/lib/common.sh`, `solution/bin/nsit`, `solution/commands/allow.md` (new), `solution/skills/remember/SKILL.md`, `solution/.claude-plugin/plugin.json`, `README.md`, `tests/test_block.sh` (new)

**Where it stands:** in a PR, which I merge once it's open and clean; then task 8 (secret hardening).
