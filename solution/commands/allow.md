---
description: Lift a block on a never-say-it-twice rule (the person's call, never Claude's)
argument-hint: <rule id>
disable-model-invocation: true
---

never-say-it-twice-allow: $ARGUMENTS

The person lifted the block on the rule `$ARGUMENTS`: the plugin's prompt hook has reset its break count, so
the next attempts get reminders again before it is blocked. Say so in one line. If the rule itself is wrong,
offer to change it (`nsit supersede`), but don't change it unless the person asks.
