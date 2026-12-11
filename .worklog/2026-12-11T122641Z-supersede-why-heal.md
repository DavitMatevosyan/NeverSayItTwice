# Supersede, the real "why", newest first, and healing old maps

**Their words:**

> [pasted: a screenshot of `nsit map` in Davit's project: key-logic notes fine; superseded ADRs (0004, 0029, 0013, 0023) still active; garbled lines and the ADR-0016 stale warning still there; key-logic lines without their "why"]

> thats on me, didnt update the local branch

> [pasted: a screenshot after reinstalling: release and clean lines work; still wrong: "newest first" not sorted, superseded ADRs active, "trekky" still [redacted] in paths and text, a decision's "why" only says "see the ADR", key-logic lines without "why"; and a request to bump the version on every release]

> then lets move forward

(The project's coordinator passed these on and asked for one PR, then the next task.)

**What I did:**

- I read the store in Davit's project (read-only). It still held the first scan's entries: Claude had run `nsit map`, which only rebuilt the page, and the session-start scan hadn't run on the new version. Worse, those old entries had `source: docs/adr/0016-[redacted]-...`, so the new scan treated them as the person's own and refused to rewrite them. They would never have healed.
- Fixes: the scan now also rewrites entries made by its first version (why "see <file>" / who "written in <file>"), and `nsit map` runs a scan before printing.
- Superseded ADRs: "Superseded by ADR-N" archives with `replaced_by`; "partly superseded by" stays active and is shown next to the decision; a newer agreed ADR's "Supersedes:" / "Replaces:" field retires the one it names, or marks it partly superseded when it says "the parts of ADR-N".
- Running it on a copy of Davit's real store and ADRs caught a bug the made-up tests didn't: "MinIO via the S3 API" in a Supersedes field retired ADR-0003 (S3 read as ADR 3), and "the parts of ADR-0013" retired ADR-0013 completely. Only "ADR-N" counts now, and "parts of" means partly. I added both cases to the tests. On the second run: 36 entries healed, nothing redacted, only ADR-0029 (superseded) and ADR-0004 (deferred) archived, and ADR-0013/0023 shown as partly superseded. Then I deleted the copy.
- New `nsit supersede OLD --by NEW` or `--rule ... --why ...`: it archives the old entry with what replaced it, when and why, and the scan keeps it archived even if the ADR still says Agreed. I updated the remember and tidy skills.
- A decision's "why" now comes from the ADR's Context (or Consequences), cut at a sentence. Key-logic lines include their "why". "Newest first" sorts by date, then ADR number.
- I bumped the plugin to 0.2.0 and added a rule to this repo's CLAUDE.md and README: every PR that changes `solution/` bumps the version.
- 360 checks pass; `./check` all good.

**Files changed:** `solution/lib/scan.sh`, `solution/lib/common.sh`, `solution/bin/nsit`, `solution/skills/remember/SKILL.md`, `solution/skills/tidy/SKILL.md`, `solution/.claude-plugin/plugin.json`, `CLAUDE.md`, `README.md`, `tests/test_map.sh`, `tests/test_real_layout.sh`, `tests/test_supersede.sh` (new)

**Where it stands:** in a PR for Davit to merge. Next: task 2 from docs/TASKS.md (show a rule only where it belongs).
