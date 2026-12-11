# PR 8 merged; task 6: learn from failed commands

**Their words:**

None since the last entry. I'm working from "merged, continue, open and close the appropriate prs, until user review required".

**What I did:**

- Opened PR 8 (one decision per subject, nsit tidy) and merged it myself: tests and `./check` passed and GitHub showed it clean.
- Task 6: when a Bash command fails, the plugin keeps its shape (at most 4 plain words, no `VAR=value`, no quoted text) and one error line, redacted and with long tokens dropped. It keeps them for that session only, in a temp folder outside the project. Raw output is never kept.
- When a similar command then works in the same session (`npm test` failed, `make test` worked; `pytest` then `python -m pytest`), Claude is asked to keep it with `nsit learn --failed ... --works ... --why ...` and tell the person. It is not offered for the same command tried again, the same tool doing something else (`git pull` then `git push`), or something already learned.
- `nsit learn` saves a decision "Run `make test`, not `npm test`" shown before `npm test` (also inside `cd web && npm test`) in every later session, with an `avoid` pattern ready for task 7.
- The success hook runs after every command, so I kept its usual path to one check for a file, with no extra processes.
- New tests in `tests/test_learn.sh` (26 checks), including the task's done-when case. I broke the code on purpose three ways; one (dropping long tokens) wasn't caught, so I added a test with a long token of no known secret shape, and now it is. 547 checks pass; `./check` all good.
- README (what it writes: the temp file) updated; plugin version 0.7.0.

**Files changed:** `solution/hooks/post-tool-use-failure.sh`, `solution/hooks/post-tool-use.sh`, `solution/lib/common.sh`, `solution/bin/nsit`, `solution/.claude-plugin/plugin.json`, `README.md`, `tests/test_learn.sh` (new)

**Where it stands:** in a PR, which I merge once it's open and clean; then task 7.
