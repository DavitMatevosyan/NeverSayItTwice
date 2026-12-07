# Task list for building the rest in Claude Code

**Their words:**

> [pasted: an organizer's answer that judging runs on an isolated instance and dependencies must be documented in the README, about 8 lines]

> okay if that is the case, create tasks, I will give one by one to claude code, and at the end we will check all works

**What I did:**

- I stated the requirements in the README explicitly (bash 3.2+, POSIX tools, git optional, nothing else), since the organizers will only install what the README lists. Decision: stay zero-dependency rather than document extra installs.
- I stopped building and wrote `docs/TASKS.md`: 15 ordered tasks (repo setup, test runner, jobs 3, 2a, 2b, 5, 4, 6, secret hardening, bash 3.2 and headless checks, scenario runs, extensions, README, demo, final verification). Each has a goal, the why, the files and a done-check, so Davit can prompt each one in his own words in the repo's Claude Code session. I also shared it as a doc.
- Order reasoning: tests first so every later task has a cheap check; scoping before expiry because both reuse rule matching; blocking after learning because learned rules feed the block.

**Files changed:** `README.md`, `docs/TASKS.md`

**Where it stands:** done; waiting for Davit to work through the tasks in Claude Code.
