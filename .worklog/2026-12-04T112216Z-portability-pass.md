# Portability pass after the organizers' answers

**Their words:**

> [pasted: Davit's questions to the organizers about how the final round runs (same working copy between sessions? interactive or `claude -p`? git repos?) and their answer: no details, the plugin must be a portable, standard plugin that works on an empty or existing project, with many edge cases; "Please impress us", about 15 lines]

> [pasted: four more questions to the organizers (concept note, second planning session, private repo, demo project) and their answers: the work log should show how Davit thinks and steers agents, the repo may stay private until submission, no rebase or squash, use an own or the practice repository for the demo, about 20 lines]

**What I did:**

- I checked the scaffold against what we can no longer assume: git, an existing CLAUDE.md, a person answering permission prompts, and the working copy surviving between sessions.
- Decision: keep the project store (`.claude/nsit/`) as the source of truth, because rules there can be read, reviewed and committed by a team, and add a backup copy in the plugin's data folder that is restored only when the project store is missing. Why: a reset working copy would otherwise make the plugin look like it forgot everything.
- Decision: the PreToolUse hook approves the plugin's own `nsit` command when it is a single plain command (no pipes, chaining, redirects or `$(...)`). Why: in a headless run nobody answers a permission prompt, so saving a rule would silently fail. Anything else falls back to the normal permission flow.
- Project root is now found without git: the variable SessionStart exports for the session, then `CLAUDE_PROJECT_DIR`, then the nearest folder with `.claude/nsit`, `.git`, `CLAUDE.md` or `.claude`, then the current folder.
- Every hook has a 10 s timeout and exits 0 on its own errors; rule files are written atomically; `state/` is git-ignored. No Stop hook, to avoid loops in headless runs.
- I added a "Works anywhere" section to the README and listed the backup folder under "What it writes, and where".
- I tested: an empty non-git folder, a run from a subfolder, a session after the store was deleted (rules restored), the auto-approve against chained and substituted commands (not approved), and hooks fed broken input (exit 0).
- I looked for the "practice repository" the organizers mention: the starter kit doesn't contain one (`try-plugin` says "We don't ship one").

**Files changed:** `README.md`, `solution/lib/common.sh`, `solution/bin/nsit`, `solution/hooks/hooks.json`, `solution/hooks/session-start.sh`, `solution/hooks/pre-tool-use.sh`, `solution/skills/remember/SKILL.md`

**Where it stands:** done for this pass, not committed. Jobs 2, 3, 4, 6 and most of 5 are still TODOs.
