# Fix the scan after the first run on a real project

**Their words:**

> [pasted: a screenshot of Claude in Davit's own project summing up `.claude/nsit/map.md`: release unknown although CLAUDE.md names v1.1, only 2 of 38 ADRs picked up, both garbled, terms and key logic empty]

(The project's coordinator passed the screenshot on and listed the three problems.)

**What I did:**

- I asked for read access to Davit's project folder on his computer and read only the ADR folder, CLAUDE.md and the plugin's store there. Nothing from that project went into this repo; the tests use made-up ADRs in the same layout.
- I found six causes. Empty fields (no date) collapsed in a tab-separated `read`, so the decision text landed in `dated` and the rule was cut. `- **Status:** Agreed` lines weren't read. Session start ran hundreds of processes for 38 ADRs and hit the 10 s hook limit, which left half-written `.tmp` files (the store showed more ADRs arriving with each new session). The release stage in CLAUDE.md ("Current stage: v1.1 ...") wasn't a source. Windows line endings broke the parsing. The secret filter turned prose like "theme tokens: Components take..." into `[redacted]`.
- I rewrote the scan: all ADRs are parsed in one awk run and all glossaries in another, one redaction pass, one writer, and one index pass for the digest and the map. Session start is now one `nsit start` process. 38 real ADRs take about 0.25 s here.
- ADR entries now follow their ADR: proposed ones are kept and listed as "proposed", superseded, deferred or rejected ones go to the archive, and an edited ADR updates its entry. An entry the person made is never overwritten. This also repairs the garbled entries already in Davit's store on the next session.
- The release can come from a "current stage" line or a "(current)" table row in CLAUDE.md or README, or from Directory.Build.props. A stage counts as in progress: "until 1.1 ships" only ends when the stage moves past 1.1.
- I added `tests/test_real_layout.sh` (38 ADRs in the same list style with every status variant, CRLF files, paths with spaces, repair of a garbled entry, prose that isn't a secret). 291 checks pass and `./check` is all good. I also ran the plugin on a temporary copy of Davit's 38 ADRs and CLAUDE.md: all 38 read, none garbled, nothing falsely redacted, release 1.1 in progress. Then I deleted the copy.

**Files changed:** `solution/bin/nsit`, `solution/lib/scan.sh`, `solution/lib/common.sh`, `solution/hooks/session-start.sh`, `README.md`, `tests/lib.sh`, `tests/test_real_layout.sh` (new)

**Where it stands:** fixed and tested, in a PR; waiting for Davit to merge it and start a new session in his project.
