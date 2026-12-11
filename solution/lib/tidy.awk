# tidy.awk (after subject.awk): what to clean up in the project's instructions.
#   awk -f subject.awk -f tidy.awk -v maxlines=300 -v maxbytes=30000 CLAUDE.md... rules/*.md
# Prints one finding per line:
#   - CLAUDE.md lines that say the same thing as another line or as a saved decision
#   - saved decisions on the same subject (two that could contradict); pairs of ADR entries are left to the ADRs
#   - a CLAUDE.md over the length budget
# Markdown files whose path has /rules/ are decisions; any other file is an instruction file (CLAUDE.md).

function words_of(text,   S, w, out) {
  NW = subj_words(text, S); out = " "
  for (w in S) out = out w " "
  return out
}
function set_of(str, S,   n, a, i) { split("", S); n = split(str, a, " "); for (i = 1; i <= n; i++) S[a[i]] = 1 }
# Same thing said twice: 80% of the larger word set shared.
function dup(wa, na, wb, nb,   n, a, i, sh, big) {
  big = (na > nb) ? na : nb
  if (na == 0 || nb == 0 || (na < nb ? na : nb) < 0.8 * big) return 0
  n = split(wa, a, " "); sh = 0
  for (i = 1; i <= n; i++) if (index(wb, " " a[i] " ")) sh++
  return sh >= 0.8 * big
}
function short(t) { gsub(/^[ \t]*([-*+]|[0-9]+\.)[ \t]+/, "", t); gsub(/^[ \t]+|[ \t]+$/, "", t); return length(t) > 90 ? substr(t, 1, 87) "..." : t }
function clash(i, j,   p, q) {   # can two decisions clash at all? (same idea as overlap() in subject-match.awk)
  p = substr(RREL[i], 1, 3); q = substr(RREL[j], 1, 3)
  if (p != "" && q != "" && p != q) return 0
  if (RSC[i] == "global" || RSC[j] == "global" || RSC[i] == "" || RSC[j] == "" || RSC[i] != RSC[j]) return 1
  return RWH[i] == RWH[j]
}
function flush_rule() {
  if (cur == "" || V["id"] == "" || (V["kind"] != "" && V["kind"] != "decision")) return
  if (V["status"] != "active" && V["status"] != "waiting") return
  nr++; RID[nr] = V["id"]; RTX[nr] = V["rule"]; RW[nr] = words_of(V["rule"]); RN[nr] = NW
  RSC[nr] = V["scope"]; RREL[nr] = V["release"]; RSCAN[nr] = (V["origin"] == "scan")
  RWH[nr] = (V["scope"] == "paths") ? V["paths"] : (V["scope"] == "moment") ? V["moment"] : (V["scope"] == "task") ? V["task"] : ""
}
FNR == 1 {
  flush_rule(); cur = ""; split("", V); fm = 0; fence = 0
  isrule = (FILENAME ~ /\/rules\/[^\/]*\.md$/)
  if (isrule) { cur = FILENAME; if ($0 == "---") { fm = 1; next } }
  else { md = (FILENAME ~ /\/\.claude\/CLAUDE\.md$/) ? ".claude/CLAUDE.md" : "CLAUDE.md"; MDN[md] = 0; MDB[md] = 0; MDO[++nmd] = md }
}
isrule && fm && $0 == "---" { fm = 0; next }
isrule && fm { i = index($0, ":"); if (i) { k = substr($0, 1, i - 1); v = substr($0, i + 1); sub(/^ /, "", v); V[k] = v }; next }
isrule { next }
{ MDN[md]++; MDB[md] += length($0) + 1 }
/^[ \t]*(```|~~~)/ { fence = !fence; next }
fence || /^[ \t]*(#|\||<!--|$)/ { next }
{
  w = words_of($0)
  if (NW < 3) next
  nl++; LW[nl] = w; LN[nl] = NW; LAT[nl] = md ":" FNR; LTX[nl] = $0
}
END {
  flush_rule()
  # CLAUDE.md lines said twice.
  for (i = 1; i <= nl; i++) {
    if (DONE[i]) continue
    for (j = i + 1; j <= nl; j++)
      if (!DONE[j] && dup(LW[i], LN[i], LW[j], LN[j])) { print "said twice: " LAT[i] " and " LAT[j] ": \"" short(LTX[i]) "\""; DONE[j] = 1 }
  }
  # A CLAUDE.md line that repeats a saved decision.
  for (i = 1; i <= nl; i++)
    for (j = 1; j <= nr; j++)
      if (dup(LW[i], LN[i], RW[j], RN[j])) { print "said twice: " LAT[i] " repeats the saved decision " RID[j] ": \"" short(LTX[i]) "\""; break }
  # Saved decisions on the same subject.
  for (i = 1; i <= nr; i++) {
    set_of(RW[i], A)
    for (j = i + 1; j <= nr; j++) {
      if (RSCAN[i] && RSCAN[j]) continue
      if (!clash(i, j)) continue
      set_of(RW[j], B)
      if (subj_dup(A, B)) print "said twice: decisions " RID[i] " and " RID[j] ": \"" short(RTX[i]) "\""
      else if (subj_same(A, B)) print "same subject: " RID[i] " (\"" short(RTX[i]) "\") and " RID[j] " (\"" short(RTX[j]) "\"): keep one"
    }
  }
  for (i = 1; i <= nmd; i++) {
    m = MDO[i]
    if (MDN[m] > maxlines || MDB[m] > maxbytes)
      print "too long: " m " has " MDN[m] " lines, " int(MDB[m] / 1024) " KB (budget " maxlines " lines or " int(maxbytes / 1024) " KB); every line is read in every session"
  }
}
