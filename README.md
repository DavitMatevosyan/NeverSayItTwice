# Rules with receipts (never-say-it-twice)

A Claude Code plugin that gives Claude a project memory. It keeps what the project agreed, with who said it,
when and why; retires a rule when its condition is met; shows each rule only in the folder, task or moment
it belongs to; learns from commands that failed; keeps the instructions short; and blocks an action once a
rule has been broken more than once.

> Status: all six jobs are built and covered by `tests/run`. The original challenge brief is in [docs/CHALLENGE.md](docs/CHALLENGE.md).

## Install

```
/plugin marketplace add DavitMatevosyan/<repo>
/plugin install never-say-it-twice@never-say-it-twice
```

or in one step: `/plugin install never-say-it-twice --marketplace DavitMatevosyan/<repo>`.
To try it from a checkout: `./try-plugin ~/some-project`.

## What it does

| Job | How | Status |
|---|---|---|
| Remember what was agreed, and why | `UserPromptSubmit` spots decisions said in passing; the `remember` skill saves them with `nsit add` (rule, why, who, when); `SessionStart` brings back the project-wide ones. | built |
| Learn the project (project map) | `SessionStart` runs `nsit scan`: it reads what the project already states (version, git tags, dated CHANGELOG, the current stage named in CLAUDE.md or README, Glossary sections, ADRs) and keeps it as dated decisions and terms. ADR entries follow their ADR: proposed ones are listed as proposed, superseded, deferred or rejected ones move to the archive, and an edited ADR updates its entry. The `map` skill has Claude keep key logic (how a part of the code works, tied to its files) and terms. Decisions can be tied to a release (`--release pre:2.0` / `post:2.0`) and retire or start on their own. Terms come back when a prompt uses them, key logic when its files are opened. | built |
| Know when a rule stops applying | A rule can carry `expires_when`: `date:2026-12-20`, `merged:feature/redesign`, `tag:v2.0`, `file-exists:<path>` or `file-missing:<path>`. `SessionStart` (and `nsit check`) moves a rule whose condition is met to the archive, with the date and the reason, and says so in one line. A branch counts as merged when a merge commit made since the rule names it (also after the branch is deleted), or when its newer work is in the checked-out branch. Outside git, `merged:` and `tag:` can't be told, so the rule stays. It also reports what may be stale, without changing anything: `CLAUDE.md` lines whose backticked path, npm/pnpm/yarn script or make target is gone, and entries whose `anchors` (files, or code names like `retryPayment`) left the code; Claude is asked to propose one replacement edit for each. Only backticked text is checked, and a path only when its first folder exists or it ends in a file type, so branch names, URLs and globs don't raise false alarms. | built |
| Apply a rule only where it belongs | Rules are scoped `global`, `paths`, `task` or `moment`. A `paths` rule (`src/api/**`) shows when Claude reads or edits a file there; a `moment` rule shows before its command (`Bash(git push*)`, also inside `cd x && git push`) or file edit (`Edit(src/gen/**)`, which covers Write); a `task` rule shows when the prompt uses one of its keywords (an ADR decision needs two of its title words; at most 3 per prompt). Each shows once per session; `SessionStart` only counts them. | built |
| Learn from what went wrong | `PostToolUseFailure` keeps a failed command's shape and one error line (redacted, long tokens dropped, never the raw output) for the rest of the session only, in a temp folder outside the project. When a similar command then works (`npm test` failed, `make test` worked; `pytest` then `python -m pytest`), `PostToolUse` asks Claude to keep it with `nsit learn --failed ... --works ... --why ...`. That saves a decision shown before the failing command in every later session, with an `avoid` pattern. The same command tried again, or the same tool doing something else (`git pull` then `git push`), is not offered. | built |
| Keep the instructions clean | One decision per subject: `nsit add` adds nothing when the same thing was already said, and refuses a decision on a subject that already has one (same key words, a shared anchor, or tools of one family such as npm/pnpm/yarn), pointing to `nsit supersede OLD --rule ...`, which retires the old one into the archive with what replaced it, when and why. When a prompt sounds like a decision, the decisions already made on that subject are shown with it. ADRs marked "Superseded by", or named in a newer ADR's "Supersedes"/"Replaces", are retired the same way ("partly superseded by" is shown next to the decision). `nsit tidy` (counted at session start) reports CLAUDE.md lines said twice or repeating a decision, decisions on the same subject, and a CLAUDE.md over 300 lines or 30 KB; the `tidy` skill has Claude propose one in-place edit for each. | built |
| Stop a rule being broken again | A rule can carry `avoid`: a command (`npm test`, also inside `cd web && npm test`), a path glob for edits (`src/gen/**`; reading is fine) or `Bash(...)`/`Edit(...)`. `PreToolUse` counts each break per rule, across sessions: two reminders with the rule, who and why, then a deny. Only the person lifts a block, with `/never-say-it-twice:allow <id>` (a command Claude can't run); while a rule is blocked, `nsit` won't retire it and Claude can't edit the counters or the rule's file. A correction ("I told you not to...") asks Claude to add an `avoid` to the rule, or adopt the CLAUDE.md line as one. | built |

## What it writes, and where

Inside the project you use it in, unless noted:

| Path | What |
|---|---|
| `.claude/nsit/rules/<id>.md` | One decision per file, with its receipt (who, when, why, dates, release, scope, expiry, anchors, avoid). |
| `.claude/nsit/terms/<id>.md` | One term or definition per file, with its other names, source and dates. |
| `.claude/nsit/logic/<id>.md` | One key-logic note per file: how a part of the code works, why, its files and dates. |
| `.claude/nsit/archive/<id>.md` | Entries that expired, shipped past their release or were superseded. Never shown to Claude. |
| `.claude/nsit/map.md` | The project map: release and release history, decisions, terms, key logic, what retired. Generated; rewritten only when it changes. |
| `.claude/nsit/state/` | Shown-once lists per session, and `breaks` (how often each rule was broken; kept across sessions). Git-ignored (per machine). |
| `$TMPDIR/never-say-it-twice-<uid>/<session>.failed` | For the current session only: the shape of each failed command and one error line, redacted, so a similar command that then works can be offered to `nsit learn`. Never raw output; cleared after a day. |
| `~/.claude/plugins/data/<plugin>/projects/<project>/` | Backup copy of `rules/`, `terms/`, `logic/` and `archive/`, used only to restore a reset working copy. Removed when the plugin is uninstalled. |

Every entry has three dates: `dated` (when it was decided or stated; for an ADR its own date), `when` (when it
was saved) and `verified` (when the plugin last saw its files still there, refreshed at most weekly).

Nothing is written to a project until there is something to keep: an empty folder stays empty until the first
saved entry, and a project with no glossary, ADRs or saved entries gets no `.claude/nsit/`. The scan reads only
a fixed set of files (top-level and `docs/` markdown up to 60 files, ADR folders, CHANGELOG, manifests), never
the whole tree, and parses all ADRs in one `awk` run and all glossaries in another, so session start stays well
inside the hook time limit on a large monolith and on Windows, where starting a process is slow (38 ADRs: about
0.3 s on Linux).
| `CLAUDE.md` | Only when you accept an edit Claude proposes (replacing a line, not adding one). |

**Secrets:** every value passes through `nsit redact` before it is written, also into ids and file names:
known key and token shapes, `NAME=value` for secret-like names, values from the project's `.env` files
(`.env`, `.env.local`, ... at the top and two folders down, examples excluded), and long random-looking tokens
of no known shape (32+ characters that switch between letters and digits like random text does, long hex,
base64) are replaced with `[redacted]`. A plain word under an ordinary name (`POSTGRES_DB=shop`) is kept, and
so is a plain word used as a folder name in a path. Failed commands keep only their shape and one cleaned-up
line, for the session only. At every session start the store is scrubbed again with the current rules (a value
added to `.env` later is removed from older entries, and an id that held it is renamed), then the backup is
refreshed from it. CamelCase names and long file paths are kept; a UUID or commit hash in text may be hidden.

## Works anywhere

Built for a project it has never seen, so it assumes as little as possible:

| Situation | What the plugin does |
|---|---|
| Empty folder, no git, no CLAUDE.md | Works. The store is created on the first saved rule; nothing is written before. Project root is found from Claude Code's `CLAUDE_PROJECT_DIR`, else the nearest folder with `.claude/nsit`, `.git`, `CLAUDE.md` or `.claude`, else the current folder. |
| Existing project with its own CLAUDE.md | Leaves it alone unless you accept an edit; its lines are treated as written rules for staleness and repeat-break checks. |
| Headless (`claude -p`) | Hooks only add context or decide; the plugin auto-approves its own `nsit` command (a single plain command, nothing chained), so saving a rule needs no permission prompt. No Stop hooks, so no loops. |
| Working copy reset between sessions | Rules are also copied to the plugin's data folder (`~/.claude/plugins/data/...`) and restored at session start if `.claude/nsit/` is gone. |
| Git-based conditions without git | `merged:` and `tag:` conditions count as unknown and the rule stays; nothing errors. |
| Two sessions at once | Rule files are written atomically. |
| A plugin bug | Every hook has a 10 s timeout and exits 0 on its own errors, so it can never block a session by accident. |

## Network calls

None. The plugin is bash and standard Unix tools; it makes no network calls and no model calls of its own.
Claude Code's own model calls are unchanged.

## Requirements

Nothing to install beyond Claude Code. The plugin only uses tools that ship with stock macOS and with any
Linux base image:

- `bash` 3.2 or later (macOS ships 3.2; no bash 4 features are used)
- POSIX `awk`, `sed`, `grep`, `tr`, `cut`, `date`, `mkdir`, `cp`, `mv`, `ls`, `wc`
- `git`: optional. Without it, `merged:` and `tag:` expiry conditions count as unknown and the rule stays.

Not needed: jq, Node, Python, Homebrew packages, network access.

## Layout

```
solution/
  .claude-plugin/plugin.json
  hooks/hooks.json            hook wiring
  hooks/*.sh                  one script per hook event
  lib/common.sh               JSON in/out without jq, store paths, redaction, break counters
  lib/subject.awk             "same subject?" (key words, tool families), used by add, tidy and the hooks
  lib/subject-match.awk       saved decisions on the same subject as a text
  lib/tidy.awk                lines said twice, same-subject decisions, CLAUDE.md length
  bin/nsit                    the CLI that reads and writes rules (on Claude's PATH)
  skills/remember/SKILL.md    how to keep a decision well
  skills/tidy/SKILL.md        how to clean up instructions
  skills/map/SKILL.md         how to keep key logic and terms in the project map
  commands/allow.md           /never-say-it-twice:allow <id>: the person lifts a block
  lib/scan.sh                 reads release, CHANGELOG, glossaries and ADRs (no writes)
tests/
  run                         runs every tests/test_*.sh (or the ones named); no model calls, no network
  lib.sh                      fresh temp project per test: empty, plain (no git), git, monolith (3200 files)
  test_*.sh                   one file per job; test_map.sh covers the project map
```

## Development notes

- Build in WSL or Linux; `.gitattributes` keeps LF line endings.
- `solution/bin/nsit` must be committed as executable: `git add --chmod=+x solution/bin/nsit`.
- Run `tests/run` after every change, and `./check` before hand-in.
- macOS ships bash 3.2. Run the tests under it too: `docker run --rm -v "$PWD":/w -w /w bash:3.2 bash tests/run`
  (BusyBox tools, no git, so the git cases fail there; everything else must pass). Things bash 3.2 gets wrong:
  a `case` inside `$( )` doesn't parse, and `${var//x/y}` on long text is very slow (seconds per call).
- Bump `version` in `solution/.claude-plugin/plugin.json` with every change to `solution/`, or `/plugin update` keeps the old cached copy.
