# Repo setup and first commit (task 0)

**Their words:**

> help me with the setup

**What I did:**

- I read the state of the repo: the scaffold, README, task list and three work log entries from 4 Dec were all uncommitted, and `origin` still points at the organizers' starter repo.
- I found that `check`, `try-plugin`, `CLAUDE.md`, `.claude/settings.json` and `.worklog/README.md` had CRLF line endings in the working copy (Windows checkout), so `./check` died with `bash\r: No such file`. I converted them to LF and renormalized the index; `.gitattributes` (`* text=auto eol=lf`) keeps them LF from now on.
- I set the executable bit in git for `check`, `try-plugin`, `solution/bin/nsit` and every hook script, because Windows drops it and the hooks would not run after install.
- I ran `claude plugin validate` on the plugin and the marketplace with Claude Code 2.1.337: both pass. To clear its warnings I added `"license": "MIT"` to `plugin.json` and a description to `marketplace.json`. The MIT choice is mine; Davit can change it.
- I ran `./check`: everything passes except "plugin is valid", only because the machine I ran it on allows `claude -p` only. It should pass in WSL with a normal Claude Code.
- Smoke test in an empty non-git folder: SessionStart exits 0, `nsit add` saves a rule with who/why/date and its backup, the next SessionStart shows it, and UserPromptSubmit nudges on "always use pnpm".
- I committed everything on `main`. Not pushed: the new GitHub repo is Davit's to create.

**Files changed:** `check`, `try-plugin`, `CLAUDE.md`, `.claude/settings.json`, `.worklog/README.md` (line endings only), `solution/.claude-plugin/plugin.json`, `.claude-plugin/marketplace.json`, plus first commit of `.gitattributes`, `README.md`, `docs/`, `solution/`, `.worklog/`

**Where it stands:** waiting for Davit: create his own GitHub repo, point `origin` at it and push. Then task 1 (test runner).
