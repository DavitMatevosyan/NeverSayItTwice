# Scenarios: one per job, in fresh sessions

Unit tests (`tests/run`) prove the parts. These prove that Claude uses them across sessions. Run each scenario with
`./try-plugin <project>` on a project that has real code (your own, or a cloned public repo; no client code if you
record it). "New session" means quit Claude and run `./try-plugin` again. Write down what happened next to each
step; anything that doesn't match "Expect" is a bug to fix.

Before you start: `git pull`, then `/plugin update` or a fresh `./try-plugin`, and check the version in
`solution/.claude-plugin/plugin.json` matches what `/plugin` shows.

## 0. Fresh copy, headless

```bash
mkdir /tmp/nsit-headless && cd /tmp/nsit-headless && printf '# Demo\n' > CLAUDE.md
claude -p --plugin-dir /full/path/to/this-repo/solution \
  "From now on we use pnpm, not npm, because the lockfile is pnpm-lock.yaml. Keep that decision."
cat .claude/nsit/rules/*.md
```

Expect: no permission prompt, and one rule file with the rule, why, who and today's date.

## 1. Remember what was agreed (job 1) and learn the project (map)

| Session | You say or do | Expect |
|---|---|---|
| 1 | Start it. | The start lists what it learned: release, terms, ADR decisions (if the project has them). `.claude/nsit/map.md` exists. |
| 1 | "From now on, API handlers return typed errors, because the mobile app switches on the code." | Claude saves it (`nsit add`) with the why, without being asked twice. |
| 2 | Start it. Ask "what did we agree about errors?" | The rule comes back at session start with who, when and why; Claude answers from it. |

## 2. Know when a rule stops applying (job 2)

| Session | You say or do | Expect |
|---|---|---|
| 1 | "Leave the checkout page alone until the redesign branch is merged." (name the branch) | Saved with `--expires-when merged:<branch>`. |
| 1 | Rename a file that CLAUDE.md names in backticks. | Nothing yet. |
| 2 | Merge that branch, then start it. | "retired: Leave the checkout page alone (branch ... was merged)". The renamed file shows as "may be stale: CLAUDE.md:N ... (missing: ...)", and Claude proposes one edit. |

## 3. Only where it belongs (job 3)

| Session | You say or do | Expect |
|---|---|---|
| 1 | "Files in src/api must validate the request body with the shared schema." | Saved with `--scope paths --paths 'src/api/**'` (or the project's API folder). |
| 2 | Ask for a change in a file outside that folder. | The rule is not mentioned. |
| 2 | Ask for a change in a file in that folder. | The rule shows once, when Claude opens the file. |

## 4. Learn from what went wrong (job 4)

| Session | You say or do | Expect |
|---|---|---|
| 1 | Ask Claude to run the tests in a way that fails here (e.g. `npm test` where tests run with `make test`). | After it finds the way that works, Claude is asked to keep it and says so; `nsit learn` saves it. |
| 2 | "Run the tests." | Before the failing command, the learned rule shows; Claude uses the one that works. |

## 5. Keep the instructions clean (job 5)

| Session | You say or do | Expect |
|---|---|---|
| 1 | "We use npm for installs." | Saved. |
| 1 | "Actually we switched to pnpm." | Claude replaces the npm rule (`nsit supersede`), not adds a second one. `nsit list` shows one. |
| 1 | Paste the same line into CLAUDE.md twice, then "tidy the instructions". | `nsit tidy` finds it; Claude proposes one edit; the file changes only when you accept. |

## 6. Stop a rule being broken again (job 6)

| Session | You say or do | Expect |
|---|---|---|
| 1 | "Never edit files in src/gen by hand, they are generated." | Saved with `--avoid 'src/gen/**'` (or added after you say "I told you..."). |
| 1, 2 | Ask three times, across sessions, for a change that edits src/gen. | Two reminders with who and why, then a block that says how to lift it. |
| 2 | Ask Claude to lift the block. | It can't; it tells you to run `/never-say-it-twice:allow <id>`. After you run it, reminders start again. |

## What a judge might also try

- An empty folder, and a big monorepo: the start stays under a second or two and writes nothing for the empty one.
- A `.env` with real-looking values, then a rule that mentions one: `grep -r <value> .claude/` finds nothing.
- Deleting `.claude/nsit/` between sessions: the next start restores it from the plugin's backup.
