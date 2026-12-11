# PR 10 merged; task 8: secret hardening

**Their words:**

None since the last entry. I'm working from "merged, continue, open and close the appropriate prs, until user review required".

**What I did:**

- Opened PR 10 (block a rule that keeps getting broken) and merged it myself: tests and `./check` passed and it was clean.
- Task 8: redaction now also drops long random-looking tokens of no known shape. That means 32+ characters that switch between lower case, upper case and digits as often as random text does, long hex, and base64. CamelCase code names and long paths are kept.
- `.env` values are read from `.env` and `.env.*` at the top and two folders down (e.g. `backend/.env`), examples excluded. A plain word under a secret-like name (a dev password that is the project's name) is hidden in text but kept as a folder name in a path.
- At every session start the whole store is scrubbed again with the current rules. Only changed files are rewritten, and an id that held a secret is renamed. The backup is then refreshed from the clean store.
- The scrub's first version marked files by path, and a path that held the secret got redacted too, which wrote a second copy of the file. The new test caught it, and files are now marked by number. A map line showing a path was also redacted on every start; that's fixed too.
- I checked the new token rule against Davit's real ADRs, store and CLAUDE.md on his machine (read-only, printing only file names and the first characters of any hit). Nothing in them was flagged. One example UUID in another doc would be hidden, which I noted in the README.
- New `tests/test_secrets.sh` (19 checks): every secret shape, a random token, base64 and `.env` values (also in `backend/.env`) through every writer (add, term, logic, learn, supersede, glossary and ADR scan, the failure hook). Then it searches the store, the backup and the session temp files: zero hits. 605 checks pass; `./check` all good.
- README secrets section updated; plugin version 0.9.0.

**Files changed:** `solution/lib/common.sh`, `solution/bin/nsit`, `solution/.claude-plugin/plugin.json`, `README.md`, `tests/test_secrets.sh` (new), `tests/test_learn.sh`

**Where it stands:** in a PR, which I merge once it's open and clean; then task 9 (portability).
