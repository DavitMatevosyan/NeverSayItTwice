# subject-match.awk (after subject.awk): the saved decisions on the same subject as a text.
#   awk -f subject.awk -f subject-match.awk -v text=... [-v anchors=a,b] [-v exclude=ID]
#       [-v scope=paths -v where=src/api/**] [-v release=pre:2.0] rules/*.md
# Decisions that can't clash are skipped: two folder rules for different folders, two command rules for
# different commands, two task rules for different tasks, and a "pre" and a "post" decision for a release
# (one ends as the other starts).
# Prints, one per line, fields \037: "dup" or "same", the id, the rule. Saying the same thing ("dup") first.
function flush(   i, n, a, hit) {
  if (cur == "" || V["id"] == "" || V["id"] == exclude) return
  if (V["status"] != "active" && V["status"] != "waiting" && V["status"] != "proposed") return
  if (V["kind"] != "" && V["kind"] != "decision") return
  if (!overlap()) return
  subj_words(V["rule"], R)
  hit = ""
  if (subj_dup(T, R)) hit = "dup"
  else if (subj_same(T, R)) hit = "same"
  else if (anchors != "" && V["anchors"] != "") {
    n = split(V["anchors"], a, ",")
    for (i = 1; i <= n; i++) { gsub(/^[ \t]+|[ \t]+$/, "", a[i]); if (a[i] != "" && index("," anchors ",", "," a[i] ",")) hit = "same" }
  }
  if (hit == "dup") D[++nd] = "dup\037" V["id"] "\037" V["rule"]
  else if (hit != "") S[++ns] = "same\037" V["id"] "\037" V["rule"]
}
function list_overlap(x, y,   n, a, i) {
  gsub(/[ \t]*,[ \t]*/, ",", x); gsub(/[ \t]*,[ \t]*/, ",", y)
  n = split(x, a, ",")
  for (i = 1; i <= n; i++) if (a[i] != "" && index("," y ",", "," a[i] ",")) return 1
  return 0
}
function overlap(   p, q) {
  p = substr(release, 1, 3); q = substr(V["release"], 1, 3)
  if (p != "" && q != "" && p != q) return 0
  if (scope == "" || scope == "global" || V["scope"] == "" || V["scope"] == "global" || scope != V["scope"]) return 1
  if (scope == "paths") return list_overlap(where, V["paths"])
  if (scope == "moment") return list_overlap(where, V["moment"])
  if (scope == "task") return list_overlap(tolower(where), tolower(V["task"]))
  return 1
}
BEGIN { subj_words(text, T); gsub(/[ \t]*,[ \t]*/, ",", anchors) }
FNR == 1 { flush(); cur = FILENAME; split("", V); fm = 0; if ($0 == "---") { fm = 1; next } }
fm && $0 == "---" { fm = 0; next }
fm { i = index($0, ":"); if (i) { k = substr($0, 1, i - 1); v = substr($0, i + 1); sub(/^ /, "", v); V[k] = v } }
END { flush(); for (i = 1; i <= nd; i++) print D[i]; for (i = 1; i <= ns; i++) print S[i] }
