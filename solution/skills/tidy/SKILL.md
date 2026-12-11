---
name: tidy
description: Review the project's instructions (CLAUDE.md and never-say-it-twice rules) for duplicates, contradictions, stale lines and length, and propose one clean replacement per problem. Use when asked to tidy or clean up instructions, or when the session-start digest flags problems.
---

# Tidy the instructions

1. Run `nsit tidy`. It lists lines said twice (in CLAUDE.md, or a CLAUDE.md line that repeats a saved
   decision), saved decisions on the same subject, and a CLAUDE.md over its length budget. Also read
   `CLAUDE.md` and run `nsit list` for anything it can't see (two lines that contradict in other words).
2. For each problem, propose one edit to the person:
   - **Said twice:** keep the clearest line, remove the rest. A CLAUDE.md line that repeats a saved
     decision can go: the decision comes back at session start with its why.
   - **Same subject / contradiction:** keep the newer decision (check `dated`), retire the old one:
     `nsit supersede OLD_ID --by NEW_ID --why "..."`. In CLAUDE.md, replace the old line; don't add a third.
   - **Stale:** a path, script or name that no longer exists in the code (the session start lists these
     as "may be stale: ... (missing: ...)"; `nsit check` lists them now). Find what it became (a renamed
     file, a new script name) and propose the line with that; remove it only if the thing is gone for good.
     For a saved entry, `nsit supersede OLD_ID --rule "..." --why "..." --anchors "..."`.
   - **Too long:** move folder-specific lines into decisions scoped with `--scope paths`, and lines for one
     kind of task into `--scope task`, so they show only where they apply.
3. Edit the existing line in place. Never append a line that contradicts one already there.
