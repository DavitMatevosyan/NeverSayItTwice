# Task 3: end a rule when its condition is met

**Their words:**

None since the last entry. The project's coordinator passed on Davit's "then lets move forward" again and asked me to start task 3.

**What I did:**

- A rule saved with `--expires-when` now retires on its own at session start (or when Claude runs `nsit check`). It moves to the archive with status expired, the date and the reason, and the session start says so in one line, for example "retired: Keep the v1 API (tag v2.0 exists)".
- The five conditions: `date:` (on that day or later), `merged:<branch>`, `tag:<name>`, `file-exists:<path>`, `file-missing:<path>`. `nsit add` refuses a condition it can't check.
- "Merged" was the tricky one. A branch just started from main already looks "merged" to git, so I count it only when a merge commit made after the rule names the branch (this still works after the branch is deleted, including GitHub's "Merge pull request #12 from owner/branch"), or when the branch has work newer than the rule and that work is in the checked-out branch (fast-forward). It never counts while you're on that branch, or for an old merge of a branch like develop. A squash merge of a deleted branch can't be seen, so the rule stays.
- Outside git, `merged:` and `tag:` can't be told: the rule stays, with no error.
- An expired rule isn't shown anywhere anymore (digest, folder rules, map lists it under Retired with the reason).
- New tests in `tests/test_expiry.sh` (52 checks): each condition met, not met, and unknown without git. I broke the code on purpose five ways and four were caught; the fifth (being on the branch itself) wasn't, so I added a test for it and now it is. 452 checks pass; `./check` all good.
- README row, remember skill and `nsit` help updated; plugin version 0.4.0.

**Files changed:** `solution/bin/nsit`, `solution/lib/common.sh`, `solution/hooks/session-start.sh`, `solution/skills/remember/SKILL.md`, `solution/.claude-plugin/plugin.json`, `README.md`, `tests/test_expiry.sh` (new)

**Where it stands:** in a PR for Davit to merge.
