# Build tasks

Give these to Claude Code one at a time, in order, from the top of this repo (so the work log captures it).
Each task has a **goal**, the **why** (put it in your own words when you prompt: that's what the work log
should show), the **files**, and a **done when** you can check yourself. Deadline: Wed 9 Dec, 09:00 CET.

Ground rules for every task: plain bash 3.2 and POSIX tools only (no jq, Node, Python); hooks never exit
non-zero on their own errors; nothing secret is ever written; no git assumed; works headless (`claude -p`).

| # | Task | Day |
|---|---|---|
| 0 | Repo setup and first commit | Fri |
| 1 | Test runner | Fri |
| 2 | Scope rules to folders, tasks and moments (job 3) | Fri/Sat |
| 3 | End a rule when its condition is met (job 2a) | Sat |
| 4 | Notice stale instructions (job 2b) | Sat |
| 5 | Supersede instead of append, no duplicates (job 5) | Sun |
| 6 | Learn from failed commands (job 4) | Sun |
| 7 | Block a rule that keeps getting broken (job 6) | Mon |
| 8 | Secret hardening | Mon |
| 9 | Portability: bash 3.2 and headless | Mon |
| 10 | Scenario run on a real project, per job | Mon/Tue |
| 11 | Extensions (optional) | Tue |
| 12 | README final | Tue |
| 13 | Demo video | Tue |
| 14 | Final end-to-end verification and submit | Tue |

---

## 0. Repo setup and first commit

- **Goal:** your own private GitHub repo with the scaffold committed, cloned in WSL with LF line endings.
- **Why:** the kit's scripts and the hooks are bash and fail on CRLF; Windows also drops the executable bit,
  so Claude couldn't run `nsit` after install. History must never be rewritten later, so start clean.
- **Files:** `.gitattributes`, `solution/bin/nsit`, `.claude-plugin/marketplace.json`.
- **Steps:** create the repo (private until submission); in WSL: clone, `git add --renormalize .`,
  `git add --chmod=+x solution/bin/nsit check try-plugin`, commit, push. Work in WSL from now on.
- **Done when:** `git ls-files -s solution/bin/nsit` shows `100755`; `file check` doesn't mention CRLF; `./check` has no FAIL;
  `claude plugin validate solution` passes.

## 1. Test runner

- **Goal:** `tests/run` runs plain-bash tests, one file per job, each in a fresh temp project (no git, then with git).
- **Why:** every later task needs a done-check that doesn't cost model calls, and the judges' setup is unknown,
  so tests must cover the empty / non-git / reset cases.
- **Files:** `tests/run`, `tests/lib.sh`, `tests/test_*.sh`.
- **Notes:** feed hooks hand-made JSON on stdin (as Claude Code does); set `CLAUDE_PROJECT_DIR`,
  `CLAUDE_PLUGIN_ROOT`, `CLAUDE_PLUGIN_DATA` to temp folders. Build fake secrets at runtime by joining parts
  (a literal fake key makes `./check` FAIL).
- **Done when:** `tests/run` passes and covers what exists today: `nsit add/list/digest/redact`, the
  UserPromptSubmit nudge, the `nsit` auto-approve (and its refusal of `;`, `|`, `$(...)`), restore from backup.

## 2. Scope rules to folders, tasks and moments (job 3)

- **Goal:** a rule appears only where it belongs: `paths` rules when a matching file is read or edited,
  `moment` rules before a matching command, `task` rules when the prompt mentions their keywords.
- **Why:** a rule shown everywhere is noise and gets ignored; the judges will check it stays out of unrelated work.
- **Files:** `solution/hooks/pre-tool-use.sh`, `solution/hooks/user-prompt-submit.sh`, `solution/lib/common.sh`.
- **Notes:** tool paths arrive absolute; make them relative to the project before matching. A bash `case`
  pattern's `*` already matches `/`. Show each rule once per session (keep shown ids in `state/` keyed by
  `session_id`). Keep injected text short (10,000-char cap).
- **Done when:** tests show a `src/api/**` rule injected for `src/api/x.ts`, not for `web/x.ts`; a `Bash(git push*)`
  rule before `git push` only; a `release` task rule only when the prompt mentions release; and not twice in one session.

## 3. End a rule when its condition is met (job 2a)

- **Goal:** `nsit check` archives rules whose `expires_when` is met: `date:`, `merged:<branch>`, `tag:`,
  `file-exists:`, `file-missing:`. SessionStart runs it and says in one line what retired and why.
- **Why:** "leave that page alone until the redesign is merged" must stop applying on its own once it's merged.
- **Files:** `solution/bin/nsit`, `solution/hooks/session-start.sh`.
- **Notes:** archive = move to `archive/` with `status: expired` and the reason. Outside git, `merged:`/`tag:`
  are unknown: keep the rule, no error.
- **Done when:** tests for each condition type (true, false, unknown without git), and an expired rule is no longer
  injected anywhere.

## 4. Notice stale instructions (job 2b)

- **Goal:** flag rules and CLAUDE.md lines that name things no longer in the code: missing paths, removed
  `package.json` scripts / Makefile targets, symbols in `anchors` no longer found.
- **Why:** an instruction that points at a renamed file misleads Claude more than no instruction.
- **Files:** `solution/bin/nsit` (`check`), `solution/hooks/session-start.sh`, `solution/skills/tidy/SKILL.md`.
- **Notes:** report, don't delete: SessionStart lists "may be stale: <line> (missing: <thing>)" and asks Claude
  to propose one replacement edit. Only check backticked or path-looking tokens to avoid false alarms.
- **Done when:** a test renames a file named in CLAUDE.md and in a rule's anchors; next SessionStart flags both, nothing else.

## 5. Supersede instead of append, no duplicates (job 5)

- **Goal:** `nsit supersede OLD --rule ... --why ...` replaces a rule (old one archived with `replaced_by`);
  `nsit add` refuses a rule on the same subject and points to `supersede`; `nsit tidy` reports duplicate or
  near-duplicate lines in CLAUDE.md and rules, and CLAUDE.md over a length budget.
- **Why:** contradicting lines are worse than none; the judges will repeat and reverse a decision and check the files.
- **Files:** `solution/bin/nsit`, `solution/skills/tidy/SKILL.md`, `solution/skills/remember/SKILL.md`,
  `solution/hooks/user-prompt-submit.sh`.
- **Notes:** "same subject" = same id, overlapping anchors, or most key words shared (lowercased, stop words out).
  For CLAUDE.md the skill tells Claude to edit the existing line in place (the person accepts edits).
- **Done when:** tests: "use npm" then "we switched to pnpm" leaves one active rule; saying the same thing twice
  adds nothing; `nsit tidy` finds a planted duplicate in CLAUDE.md.

## 6. Learn from failed commands (job 4)

- **Goal:** PostToolUseFailure stores a fingerprint (command shape + one redacted error line, never raw output);
  PostToolUse notices a similar command succeeding after it and asks Claude to keep it with
  `nsit learn --failed '<cmd>' --works '<cmd>' --why '...'`; next time PreToolUse warns before the known-bad command.
- **Why:** the next session shouldn't hit the same wall (wrong test command, missing env step, wrong folder).
- **Files:** `solution/hooks/post-tool-use-failure.sh`, `solution/hooks/post-tool-use.sh`,
  `solution/hooks/pre-tool-use.sh`, `solution/bin/nsit` (`learn`).
- **Notes:** "similar" = same first word or two (`npm test` vs `pnpm test`, `pytest` vs `python -m pytest`).
  A learned rule is a `moment` rule with an `avoid` pattern, so task 7 can block it if it keeps happening.
- **Done when:** tests: fail `npm test`, succeed `make test`, learn; a fresh session gets the warning before `npm test`.

## 7. Block a rule that keeps getting broken (job 6)

- **Goal:** count breaks per rule (`avoid` pattern matched in PreToolUse) across sessions: first a reminder with
  who and why, after 2 breaks a deny with the rule, who, why and how to lift it.
- **Why:** reminding again doesn't work once a rule has been ignored; a block does.
- **Files:** `solution/hooks/pre-tool-use.sh`, `solution/hooks/user-prompt-submit.sh`, `solution/bin/nsit`,
  `solution/commands/` (new).
- **Notes:** corrections ("I told you not to…") make Claude add an `avoid` to the rule, or adopt a CLAUDE.md line as
  a rule with `source: CLAUDE.md`. Lifting a block must be the person's act, not Claude's: a slash command
  (e.g. `/never-say-it-twice:allow <id>`), not an auto-approved `nsit` call.
- **Done when:** tests: third attempt to edit `src/gen/x.ts` is denied with the reason; counters survive a new session;
  Claude can't lift the block through `nsit`.

## 8. Secret hardening

- **Goal:** nothing secret can reach `.claude/nsit/` or the backup, by any path.
- **Why:** one leaked secret scores that whole try 0.
- **Files:** `solution/lib/common.sh`, all writers.
- **Notes:** add high-entropy token drop; scrub the existing store at SessionStart; never read or store tool output
  beyond one redacted line; refuse `.env` values anywhere (including `.env.local`).
- **Done when:** a test writes rules, failures and corrections containing every secret shape and a `.env` value, then
  greps the store and backup: zero hits.

## 9. Portability: bash 3.2 and headless

- **Goal:** everything runs on macOS's bash 3.2 and BSD tools, and in `claude -p`.
- **Why:** judges run an isolated macOS/Linux instance; your WSL has GNU tools and bash 5, which hide bugs.
- **Steps:** `docker run --rm -v "$PWD":/w -w /w bash:3.2 bash tests/run`; avoid `sed -i`, `\b`, `mapfile`,
  associative arrays, `${var,,}`. Headless: `claude -p --plugin-dir "$PWD/solution" "..."` in a temp project.
- **Done when:** tests pass under bash 3.2; a headless run saves a rule with no permission prompt.

## 10. Scenario run on a real project, per job

- **Goal:** one short scripted scenario per job, run with `./try-plugin` on a cloned public repo (no client code).
- **Why:** unit tests prove the parts; this proves Claude actually uses them across sessions.
- **Files:** `docs/SCENARIOS.md` (prompts per session and what to expect).
- **Done when:** all six scenarios pass in fresh sessions, and you fixed what didn't.

## 11. Extensions (optional, tie-breakers only)

Pick what's cheap after 0-10: retire rules never shown or never relevant for N sessions; turn a repeatedly failing
command into a rule; back a rule with a check (test or lint) where one fits.

## 12. README final

- **Goal:** what it does, install (one command), requirements, what it writes where, network calls (none),
  how to lift a block, how to uninstall and clean up.
- **Done when:** `./check` passes README; a reader can install from it alone.

## 13. Demo video (max 3 min)

- **Goal:** screen recording on your own or a cloned public project: a decision kept with who/why, it coming back
  next session, a rule expiring, a failure learned, a block on the third break, and the files in `.claude/nsit/`.
- **Done when:** under 3:00, no private paths, emails or client code on screen, link ready.

## 14. Final end-to-end verification and submit

- **Goal:** install exactly as the judges will, on a clean setup, and run everything.
- **Steps:** fresh WSL user or container; `/plugin install never-say-it-twice --marketplace <owner>/<repo>` (repo
  public by then); run the six scenarios; `tests/run` under bash 3.2; `./check`; read `.worklog/` for private details;
  push. No rebase, squash or force-push.
- **Done when:** all of the above pass on `main` before Wed 9 Dec, 09:00 CET, and the entry is submitted in the hackathons app.
