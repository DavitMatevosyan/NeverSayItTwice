# Starter kit analysis and plugin scaffold

**Their words:**

> added the starter kit folder,
> [pasted: the starter kit intro and the six core capabilities from the challenge page, about 12 lines]
> do an analysis for everything

> okay, so can you scaffold the initial general idea?

**What I did:**

- I read the whole starter kit (README, CLAUDE.md, check, try-plugin, manifests) and checked the Claude Code hooks, memory and plugin docs. I wrote an analysis of the six jobs with a recommended design ("rules with receipts": rules stored in `.claude/nsit/`, loaded by hooks, plain bash) and a 5-day plan, and shared it as a doc.
- I scaffolded the plugin in `solution/`: hook wiring for SessionStart, UserPromptSubmit, PreToolUse, PostToolUse and PostToolUseFailure; one script per hook with TODOs per job; a shared library (JSON without jq, redaction of secrets); the `nsit` CLI with working `add`, `list`, `show`, `digest` and `redact`; and the `remember` and `tidy` skills.
- I replaced README.md with an outline of the plugin's README and kept the challenge brief in `docs/CHALLENGE.md`. I set the marketplace owner and added `.gitattributes` for LF line endings.
- I ran a smoke test on a throwaway project: the hooks print the expected context, `nsit add` saves a rule with who/when/why, refuses a duplicate, and redacts a fake key and a `.env` value. `claude plugin validate` could not run in my environment.

**Files changed:** `README.md`, `.gitattributes`, `.claude-plugin/marketplace.json`, `docs/CHALLENGE.md`, `solution/.claude-plugin/plugin.json`, `solution/hooks/hooks.json`, `solution/hooks/session-start.sh`, `solution/hooks/user-prompt-submit.sh`, `solution/hooks/pre-tool-use.sh`, `solution/hooks/post-tool-use.sh`, `solution/hooks/post-tool-use-failure.sh`, `solution/lib/common.sh`, `solution/bin/nsit`, `solution/skills/remember/SKILL.md`, `solution/skills/tidy/SKILL.md`

**Where it stands:** not finished. The scaffold is in place and nothing is committed; jobs 2, 3, 4 and 6 and most of job 5 are TODOs.
