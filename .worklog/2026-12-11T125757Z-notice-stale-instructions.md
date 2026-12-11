# PR 6 merged; task 4: notice stale instructions

**Their words:**

> continue

(The project's coordinator passed this on and asked me to carry on with the next task.)

**What I did:**

- PR 6 (rules end on their own) was merged; I restarted my branch from main and started task 4 before Davit's "continue" arrived.
- The session start (and `nsit check`) now reports what may be stale, without changing anything:
  - `CLAUDE.md` (and `.claude/CLAUDE.md`) lines whose backticked path, npm/pnpm/yarn script or make target no longer exists, as `may be stale: CLAUDE.md:4 "<the line>" (missing: src/api/x.ts)`.
  - saved entries whose anchors are gone: files as before, and now code names too (`retryPayment` must still appear somewhere in the code, outside node_modules and build folders; one grep for all names).
  - Then one line asking Claude to propose one replacement edit per stale line and change nothing without the person's OK. The tidy skill says how.
- To avoid false alarms, only backticked text is checked, a path only counts when its first folder exists or it ends in a known file type, and a bare file name is fine anywhere in the project. Branch names (`origin/main`), URLs, globs, `.env`, `@types/node`, code blocks and `npm test` are left alone.
- I checked it against Davit's real trekky CLAUDE.md (staged read-only, plus a list of file names made on his machine). It raised no false alarms: the two candidates, a Postman collection and `Directory.Packages.props`, both exist there. I deleted the copies afterwards.
- New tests in `tests/test_stale.sh` (28 checks), including the task's "rename a file named in CLAUDE.md and in an entry's anchors: both flagged, nothing else". Four deliberate breaks were caught; one (code blocks) needed a better test first. 480 checks pass; `./check` all good.
- README, tidy skill and session-start comments updated; plugin version 0.5.0.

**Files changed:** `solution/bin/nsit`, `solution/hooks/session-start.sh`, `solution/skills/tidy/SKILL.md`, `solution/.claude-plugin/plugin.json`, `README.md`, `tests/test_stale.sh` (new)

**Where it stands:** in a PR for Davit to merge.
