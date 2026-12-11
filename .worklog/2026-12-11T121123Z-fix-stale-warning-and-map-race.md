# Fix the false stale warning and the map file race

**Their words:**

> [pasted: a screenshot of Claude in Davit's project: four key-logic notes added with the map skill, then two plugin problems: a wrong "may be stale" warning on ADR-0016 because "trekky" was redacted inside the file path, and `nsit map` printing `mv: cannot stat ...map.md.new`]

(The project's coordinator passed the screenshot on with the two bugs.)

**What I did:**

- I checked which `.env` names in Davit's project hold the value "trekky" (names only, no values printed): `POSTGRES_USER` and `POSTGRES_DB`. The redaction hid every `.env` value of 6+ characters wherever it appeared, so the project's own name vanished from text and from the ADR-0016 path, and the staleness check couldn't find the file.
- New rule: a `.env` value is hidden when its name looks secret (PASSWORD, SECRET, TOKEN, KEY, AUTH, CONNECTION, URL, ...) or when the value is not a plain word (has digits or symbols, or is 24+ characters). A plain word under an ordinary name (`POSTGRES_DB=shop`, `ASPNETCORE_ENVIRONMENT=Development`) is kept. Path fields (`anchors`, `source`) are never redacted.
- While testing I found that an entry id was made from the rule text before redaction, so a secret in a rule could end up in a file name. Ids are now made from the redacted text.
- The `mv` error: every run used the same temp file `state/map.md.new`, so two `nsit` commands run in parallel renamed each other's file. Each process now has its own temp file, and leftovers are cleaned up.
- Tests: plain project name in `.env` with a matching ADR file name (no stale warning, path intact, the password still hidden), a secret never in a file name, four parallel `nsit` runs with no errors. 303 checks pass; `./check` all good.

**Files changed:** `solution/lib/common.sh`, `solution/bin/nsit`, `tests/test_real_layout.sh`, `tests/test_redact.sh`

**Where it stands:** fixed and tested, in a PR; waiting for Davit to merge it.
