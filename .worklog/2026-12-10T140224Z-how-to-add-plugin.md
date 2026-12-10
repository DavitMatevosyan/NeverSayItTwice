# How to add the plugin without a zip

**Their words:**

> should I add the plugin? there is no zip file to be added

**What I did:**

- I explained that a Claude Code plugin is not added as a zip: it installs from the repo's marketplace (`.claude-plugin/marketplace.json` points at `./solution`), which is how the judges install it, or loads from a folder with `--plugin-dir` (what `./try-plugin` does).
- Because the new work is still on the PR branch and not on `main`, I gave two ways: try the branch now with `./try-plugin`, or merge PR 1 first and install from the marketplace like the judges.

**Files changed:** none (this entry only)

**Where it stands:** waiting for Davit to try it; PR 1 still open.
