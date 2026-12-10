---
name: map
description: Keep the project map up to date - the project's own terms and definitions, and the key logic of its code (how a part works and why) - with dates. Use when you work out how a part of the code works, when the person explains a term or a definition, or when session start says no key logic is recorded yet.
---

# Keep the project map

The map lives in `.claude/nsit/` and is summed up in `.claude/nsit/map.md` (`nsit map` prints it). It holds:

| Kind | What | Kept with |
|---|---|---|
| decision | what was agreed, who, when, why; may be tied to a release | `nsit add` (the remember skill) |
| term | a word as this project uses it: a definition or a piece of terminology | `nsit term` |
| logic | how a part of the code works and why it is that way, tied to its files | `nsit logic` |

Every entry carries dates: `dated` (when it was decided or stated), `when` (when it was saved) and `verified`
(when the plugin last saw its files still there). Session start reads what the project already states
(a Glossary section, ADRs, CHANGELOG, the version) on its own; this skill is for what only reading the code
or talking to the person can tell.

## Key logic

Keep a note when you had to read several files to understand how something works, or when the reason
behind the code is not obvious from it: a retry policy, a rounding rule, an order of operations, a cache
that must be cleared, a field that means something other than its name.

```bash
nsit logic "Payment retries" \
  --how "Three tries at 1s, 5s and 30s, then the job goes to the dead-letter queue." \
  --why "The bank rate-limits; faster retries got the account blocked." \
  --anchors "src/billing/retry.ts,src/jobs/dead-letter.ts"
```

- `--anchors` is required: the files or folders the note describes. The note appears when those files are
  opened, and is flagged as maybe stale if they disappear.
- One note per mechanism, two or three sentences. Describe what the code does and why, not the code itself.
- Leave out what any reader sees at a glance from the code or its names.

## Terms and definitions

Keep a term when the project uses a word in its own way, or when the person defines or corrects one
("a tenant is the paying organisation, not the user").

```bash
nsit term "Tenant" --means "The paying customer organisation; all data is partitioned by tenant." \
  --aka "org,customer" --who "Davit"
```

- `--aka` lists the other names people use, so the definition comes back whichever one a prompt uses.
- Add `--dated YYYY-MM-DD` when the person says when it was decided or defined.

## Rules for every entry

- Run `nsit list` first. If the entry exists, don't add a second one with other words.
- Never put a secret value in an entry (a key, token, password or anything from `.env`).
- Run `nsit` as one plain command (no pipes, `&&`, redirects or `$(...)`), so it needs no permission prompt.
- Tell the person in one line what you kept.
