# Never keep a secret: every shape is removed before a rule reaches disk or the backup.

new_project plain

t "redact removes every known secret shape"
for kind in anthropic github aws slack url bearer; do
  s="$(fake_secret "$kind")"
  out="$(printf 'value %s here\n' "$s" | nsit redact)"
  lacks "$out" "$s"
  contains "$out" "[redacted]"
done

t "redact removes NAME=value for secret-like names"
out="$(printf 'DB_PASSWORD=opensesame123 API_KEY: abcdef123456\n' | nsit redact)"
lacks "$out" "opensesame123"
lacks "$out" "abcdef123456"

t "redact removes values found in .env files, not in .env.example"
printf 'MY_SETTING=plainvalue987\nAPP_SECRET=justletters\nAPP_NAME=shopapp\n' > "$PROJECT/.env.local"
printf 'OTHER=examplevalue555\n' > "$PROJECT/.env.example"
out="$(printf 'use plainvalue987 and examplevalue555 and justletters in shopapp\n' | nsit redact)"
lacks "$out" "plainvalue987"
lacks "$out" "justletters"
contains "$out" "examplevalue555"
contains "$out" "shopapp"

t "add stores no secret in the rule or the backup"
gh="$(fake_secret github)"
out="$(nsit add --rule "Deploy with token $gh and plainvalue987" --why "DB_PASSWORD=opensesame123" 2>&1)"
contains "$out" "looked like a secret"
hits="$(grep -rlE "$gh|plainvalue987|opensesame123" "$PROJECT/.claude" "$CLAUDE_PLUGIN_DATA" 2>/dev/null)"
is_empty "$hits"
t "a secret never becomes part of a file name"
is_empty "$(find "$PROJECT/.claude" "$CLAUDE_PLUGIN_DATA" | grep -iE "bbbbbbbbbbbbbbbbbbbb|plainvalue987")"

cleanup_project
