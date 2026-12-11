---
name: tidy
description: Review the project's instructions (CLAUDE.md and never-say-it-twice rules) for duplicates, contradictions, stale lines and length, and propose one clean replacement per problem. Use when asked to tidy or clean up instructions, or when the session-start digest flags problems.
---

# Tidy the instructions

1. Read `CLAUDE.md` and run `nsit list`.
2. For each problem, propose one edit:
   - **Duplicate:** keep the clearest line, remove the rest.
   - **Contradiction:** keep the newer decision (check `dated`), replace the old line; don't add a third.
     For two nsit entries: `nsit supersede OLD_ID --by NEW_ID --why "..."`.
   - **Stale:** a path, script or name that no longer exists in the code (the session start lists these
     as "may be stale: ... (missing: ...)"; `nsit check` lists them now). Find what it became (a renamed
     file, a new script name) and propose the line with that; remove it only if the thing is gone for good.
     For a saved entry, `nsit supersede OLD_ID --rule "..." --why "..." --anchors "..."`.
   - **Too long:** move folder-specific lines into rules scoped with `--scope paths`.
3. Edit the existing line in place. Never append a line that contradicts one already there.

<!-- TODO(job 5): back this with `nsit tidy`, which finds duplicates and stale anchors deterministically. -->
