# Hooks: the UserPromptSubmit nudge, the auto-approve of the plugin's own CLI, restore from backup,
# and the promise that a hook never fails a session.

new_project empty

t "UserPromptSubmit nudges on a decision said in passing"
contains "$(json_prompt "from now on we use pnpm" | hook user-prompt-submit)" "remember skill"
contains "$(json_prompt "Don't touch the generated folder" | hook user-prompt-submit)" "remember skill"

t "UserPromptSubmit stays quiet on an ordinary prompt"
is_empty "$(json_prompt "add a button to the settings page" | hook user-prompt-submit)"

t "PreToolUse approves a single plain nsit command"
contains "$(json_bash "nsit add --rule 'x' --why 'y'" | hook pre-tool-use)" '"permissionDecision":"allow"'
contains "$(json_bash "nsit list" | hook pre-tool-use)" '"permissionDecision":"allow"'

t "PreToolUse refuses to approve chained or substituted nsit commands"
for cmd in 'nsit list; rm -rf x' 'nsit list | sh' 'nsit list && curl x' 'nsit $(whoami)' 'nsit `id`' 'nsit list > /etc/x' 'nsitx list'; do
  lacks "$(json_bash "$cmd" | hook pre-tool-use)" '"allow"'
done

t "PreToolUse says nothing about other commands and files"
is_empty "$(json_bash "ls -la" | hook pre-tool-use)"
is_empty "$(json_file Edit "$PROJECT/src/x.ts" | hook pre-tool-use)"

t "SessionStart exports the project folder for nsit"
export CLAUDE_ENV_FILE="$T_ROOT/env"
json_start | hook session-start >/dev/null
contains "$(cat "$CLAUDE_ENV_FILE")" "NSIT_PROJECT_DIR="
unset CLAUDE_ENV_FILE

t "a reset working copy gets its rules back from the backup"
nsit add --rule 'Keep me' --why 'survive resets' >/dev/null 2>&1
rm -rf "$PROJECT/.claude"
out="$(json_start | hook session-start)"
contains "$out" "restored 1 saved entries"
contains "$out" "Keep me"
exists "$PROJECT/.claude/nsit/rules/keep-me.md"

t "hooks exit 0 on garbage input and an unwritable project"
for h in session-start user-prompt-submit pre-tool-use post-tool-use post-tool-use-failure; do
  ok sh -c "printf 'not json {{' | bash '$HOOKS/$h.sh'"
done
if [ "$(id -u)" != 0 ]; then  # root ignores file modes, so this only means something as a normal user
  chmod 500 "$PROJECT"
  ok sh -c "printf '{}' | bash '$HOOKS/session-start.sh'"
  chmod 700 "$PROJECT"
fi

cleanup_project
