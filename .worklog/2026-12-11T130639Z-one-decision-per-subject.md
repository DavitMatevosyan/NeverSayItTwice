# PR 7 merged; task 5: one decision per subject, and nsit tidy

**Their words:**

> merged, continue, open and close the appropriate prs, until user review required

(The project's coordinator passed this on.)

**What I did:**

- I read "open and close the appropriate prs" as: open each PR and merge it myself once the tests and `./check` pass, and stop when something needs Davit's review. I saved that in the project's memory.
- `nsit add` now keeps one decision per subject. Saying the same thing again adds nothing ("already saved as ..."). A decision on a subject that already has one is refused, naming the existing one and pointing to `nsit supersede`; `--separate` is there for two decisions that really both hold.
- "Same subject" is decided in one awk file shared by all the checks: most key words shared (stop words out), a shared anchor, or tools of one family (npm/pnpm/yarn, jest/vitest, postgres/sqlite, ...), so "use npm" and "we switched to pnpm" match though they share no word. It doesn't count two folder rules for different folders, two command rules for different commands, or a release's "pre" and "post" decisions.
- When a prompt sounds like a decision, the hook now also lists the decisions already made on that subject, so Claude supersedes instead of adding.
- New `nsit tidy`: CLAUDE.md lines said twice, a CLAUDE.md line repeating a saved decision, saved decisions on the same subject (pairs of ADR entries are left to the ADRs), and a CLAUDE.md over 300 lines or 30 KB. It only reports; the session start says how many there are, and the tidy skill has Claude propose one in-place edit for each.
- I ran `nsit tidy` on a temp copy of Davit's real CLAUDE.md: nothing flagged, no false alarms. I deleted the copy.
- New tests in `tests/test_tidy.sh` (37 checks), including the task's done-when cases. Three deliberate breaks were all caught. 521 checks pass; `./check` all good.
- Remember and tidy skills, README and help updated; plugin version 0.6.0.

**Files changed:** `solution/lib/subject.awk` (new), `solution/lib/subject-match.awk` (new), `solution/lib/tidy.awk` (new), `solution/lib/common.sh`, `solution/bin/nsit`, `solution/hooks/user-prompt-submit.sh`, `solution/hooks/session-start.sh`, `solution/skills/remember/SKILL.md`, `solution/skills/tidy/SKILL.md`, `solution/.claude-plugin/plugin.json`, `README.md`, `tests/test_store.sh`, `tests/test_tidy.sh` (new)

**Where it stands:** in a PR, which I merge once it's open and clean, as Davit asked; then task 6.
