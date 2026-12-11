---
name: remember
description: Keep a project decision, rule or correction the person made in passing, with who said it, when and why, scoped to where it applies and with an end condition if it has one. Use when the person agrees, decides or corrects something that a later session should know.
---

# Remember a decision

Keep things a later session must know: "we use pnpm", "leave the checkout page alone until the redesign
is merged", "don't edit files in src/gen, they're generated". Skip one-off instructions for this task only.

## Before you save

1. Run `nsit list`. If a decision on the same subject exists, don't add a second one: replace it with
   `nsit supersede OLD_ID --rule "..." --why "..."` (contradicting lines are worse than none).
   `nsit add` checks this too: it adds nothing when the same thing is already saved, and refuses a decision
   on a subject that already has one, naming it. Then supersede it, or, only if the two really are separate
   decisions that both hold (Jest for the old suites, Vitest for new code), run the same add with `--separate`. The old one
   is kept in the archive with what replaced it, when and why. If another entry already says it, use
   `nsit supersede OLD_ID --by NEW_ID --why "..."`. For an ADR entry, also offer to update the ADR's status
   line ("Superseded by ADR-00NN"), since the ADR is where the project keeps it.
2. You need the **why**. If the person didn't say it, ask once in a short question.
3. Never put a secret value (key, token, password, a value from `.env`) in a rule. Describe it instead:
   "the API key lives in `.env` as `PAYMENTS_KEY`".

## Save it

```bash
nsit add --rule "Use pnpm, not npm." \
         --why "The lockfile is pnpm-lock.yaml; npm creates a second lockfile." \
         --who "Sara (agreed with Davit)" \
         --scope global
```

Choose the narrowest scope that fits:

| scope | when | extra option |
|---|---|---|
| `global` | applies everywhere in the project | none |
| `paths` | only in some folders or files | `--paths 'src/api/**,*.sql'` |
| `task` | only for a kind of task | `--task 'release,deploy,migration'` |
| `moment` | only before a certain command or edit | `--moment 'Bash(git push*)'` |

Add `--release` when the decision is tied to a release: `pre` (applies until the next release ships),
`pre:2.0` (until 2.0 ships), `post` / `post:2.0` (applies only once it has shipped). The plugin reads the
release from git tags, the CHANGELOG or the package version, and retires or starts the decision on its own.
Add `--dated YYYY-MM-DD` when the decision was made on another day than today.

Terms and definitions, and how a part of the code works, go in the project map: see the map skill.

Add `--expires-when` when the rule has an end: `date:2026-12-10`, `merged:feature/redesign`, `tag:v2.0`,
`file-exists:<path>`, `file-missing:<path>`. "Leave that page alone until the redesign is merged" is
`--expires-when merged:<the redesign branch>`: ask for the branch name if it wasn't said. The rule retires
on its own at the next session start once the condition is met; `nsit check` does it now.

Add `--avoid` when the rule forbids an action, so it can be blocked if it keeps getting broken: a command
(`--avoid 'npm test'`, which also matches `npm test -- --watch`), a path glob for edits (`--avoid 'src/gen/**'`),
or `Bash(git push --force*)` / `Edit(src/gen/**)`. Breaking it is reminded twice, then blocked; only the person
lifts a block (`/never-say-it-twice:allow <id>`). Never try to get around a block: ask the person.
A CLAUDE.md line the person wants enforced is adopted the same way, with `--source CLAUDE.md`. Add `--anchors` with the paths or names the rule depends on, so it can be
flagged when the code moves.

Run `nsit` as one plain command (no pipes, `&&`, redirects or `$(...)`): the plugin approves exactly that
shape on its own, so it also works in headless runs where nobody answers a permission prompt.

Then tell the person in one line what you kept and where.
