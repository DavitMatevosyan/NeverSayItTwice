# PR 11 merged; task 9: macOS's bash 3.2 and headless

**Their words:**

None since the last entry. I'm working from "merged, continue, open and close the appropriate prs, until user review required".

**What I did:**

- Opened PR 11 (secret hardening) and merged it myself: tests and `./check` passed and it was clean.
- Task 9: I got bash 3.2 (the version macOS ships) running here and ran the whole suite with it. 172 of 605 checks failed. Almost all came from one line: bash 3.2 can't parse a `case` inside `$( )`, which broke every `nsit add`. I fixed it.
- The remaining failure was worse: a session start with 38 ADRs took 35 seconds under bash 3.2, and hooks stop after 10. I timed each step and found one line, a `${gen//...}` check on the scan's whole output, which bash 3.2 does very slowly. With a pattern test instead, it takes 0.3 s.
- I also ran the suite with BusyBox tools (not GNU) and bash 3.2. One real problem: `grep --exclude-dir` isn't everywhere, so the code-name search now uses `find ... -exec grep`. The other failures there need git, which that box doesn't have.
- All 605 checks pass under bash 5 and bash 3.2; `./check` all good. README dev notes say how to run the bash 3.2 suite and the two traps; plugin version 0.10.0.
- I couldn't do the headless check (`claude -p` with the plugin saving a rule without a permission prompt): Claude Code isn't signed in inside my container. That one needs Davit's machine.

**Files changed:** `solution/bin/nsit`, `solution/.claude-plugin/plugin.json`, `README.md`

**Where it stands:** in a PR, which I merge once it's open and clean. Then I stop for Davit: the headless check and task 10 (a scenario run on a real project) need his machine and his judgement.
