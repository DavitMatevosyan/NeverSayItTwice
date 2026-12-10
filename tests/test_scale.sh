# A big monolith: hooks stay well inside Claude Code's 10 s hook timeout.

new_project monolith
nsit add --rule 'Services own their data' --why 'no shared tables' >/dev/null 2>&1
i=1
while [ $i -le 50 ]; do
  nsit add --rule "Scoped rule $i" --why "test $i" --scope paths --paths "services/svc$i/**" >/dev/null 2>&1
  i=$((i + 1))
done

timed() {  # timed SECONDS CMD...: runs CMD, fails if it took longer (whole seconds, POSIX date)
  local limit="$1" start end; shift
  start="$(date +%s)"; "$@" >/dev/null 2>&1; end="$(date +%s)"
  if [ $((end - start)) -le "$limit" ]; then pass; else fail "took $((end - start))s (limit ${limit}s): $*"; fi
}

t "monolith: hooks finish in under 3 s with 51 rules"
timed 3 sh -c "printf '{}' | bash '$HOOKS/session-start.sh'"
timed 3 sh -c "printf '%s' '$(json_prompt "always run lint")' | bash '$HOOKS/user-prompt-submit.sh'"
timed 3 sh -c "printf '%s' '$(json_file Edit "$PROJECT/services/svc3/pkg1/file1.go")' | bash '$HOOKS/pre-tool-use.sh'"

t "monolith: digest shows the global rule and counts the scoped ones"
out="$(json_start | hook session-start)"
contains "$out" "Services own their data"
contains "$out" "50 more decision(s)"

cleanup_project
