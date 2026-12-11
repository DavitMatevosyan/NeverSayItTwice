# Task 2: show a rule only where it belongs

**Their words:**

None since the last entry. I worked from "then lets move forward" and the task list (task 2).

**What I did:**

- Folder rules: a rule saved with `--scope paths --paths 'src/api/**'` now shows when Claude reads or edits a file there (`src/api/x.ts`), and not for `web/x.ts`, `src/apix.ts` or a shell command.
- Command rules: `--moment 'Bash(git push*)'` shows before `git push`, also inside `cd app && npm test && git push`, and not before `git pull`. `Edit(src/gen/**)` also covers Write and MultiEdit, not Read.
- Task rules: `--task release` shows when the prompt says "release" or "releases", not "prerelease". Decisions read from ADRs carry their title words as keywords, so they need two of them in the prompt; otherwise every prompt about "billing" would pull in every billing ADR. At most 3 per prompt, best match first; the rest come with the next prompt on that task.
- Key logic shows when Claude opens a file it is tied to.
- Each one shows once per session. The session-start digest only counts the scoped ones. A superseded rule never shows.
- New tests in `tests/test_scope.sh` (40 checks). I broke the code on purpose three ways (the two-keyword rule, once per session, Edit covering Write) and the tests caught each one. 400 checks pass; `./check` all good.
- PR 4 was merged, so I restarted my branch from main. Bumped the plugin to 0.3.0 and marked the job built in the README.

**Files changed:** `solution/hooks/pre-tool-use.sh`, `solution/hooks/user-prompt-submit.sh`, `solution/lib/common.sh`, `solution/lib/scan.sh`, `solution/bin/nsit`, `solution/.claude-plugin/plugin.json`, `README.md`, `tests/lib.sh`, `tests/test_scope.sh` (new)

**Where it stands:** in a PR for Davit to merge.
