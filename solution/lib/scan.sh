# shellcheck shell=bash
# Read what a project already states about itself: its release, its release history, its glossary and its
# decision records (ADRs). Plain bash 3.2 + POSIX awk.
#
# Speed matters: hooks have a 10 s timeout, and on Windows (Git Bash) every process start is slow. So the
# scan reads a short, fixed list of files (never the whole tree) and parses all ADRs in one awk run and all
# glossaries in another, instead of running tools per file or per field.

US="$(printf '\037')"   # field separator for internal records (never collapses like a tab does in `read`)

# Folders a scan never looks inside.
SCAN_SKIP='/(node_modules|vendor|\.git|dist|build|target|\.venv|venv|__pycache__|\.next|coverage|\.claude)/'

# Docs a scan reads for glossaries: top-level markdown, and markdown up to two levels into docs/ or doc/.
# At most 60 files, so a docs-heavy repo can't slow a session start.
scan_doc_files() {
  local root="$1"
  {
    ls "$root"/*.md 2>/dev/null
    find "$root/docs" "$root/doc" "$root/documentation" -maxdepth 2 -type f -name '*.md' 2>/dev/null
  } | grep -vE "$SCAN_SKIP" | head -60
}

# ADR folders, the common layouts (adr-tools, MADR, log4brains). Templates and indexes left out.
# Bash globs only (no extra processes); safe with spaces in paths.
scan_adr_files() {
  local root="$1" d f n=0
  for d in docs/adr docs/adrs docs/decisions doc/adr doc/adrs doc/decisions adr adrs decisions \
           docs/architecture/decisions architecture/decisions docs/architecture/adr; do
    [ -d "$root/$d" ] || continue
    for f in "$root/$d"/*.md; do
      [ -f "$f" ] || continue
      case "${f##*/}" in [Rr][Ee][Aa][Dd][Mm][Ee].md|[Ii][Nn][Dd][Ee][Xx].md|*[Tt][Ee][Mm][Pp][Ll][Aa][Tt][Ee]*) continue ;; esac
      printf '%s\n' "$f"
      n=$((n + 1)); [ "$n" -lt 300 ] || return 0
    done
  done
}

scan_changelog_file() {
  local f
  for f in CHANGELOG.md CHANGELOG CHANGES.md HISTORY.md; do [ -f "$1/$f" ] && { printf '%s\n' "$1/$f"; return; }; done
}

# scan_changelog ROOT -> "VERSION<TAB>DATE" per released version, newest first (Unreleased left out).
# Understands "## [1.2.0] - 2024-05-01", "## 1.2.0 (2024-05-01)", "## v1.2.0 - 2024-05-01" and the like.
scan_changelog() {
  local f
  f="$(scan_changelog_file "$1")"
  [ -n "$f" ] || return 0
  awk '
    { sub(/\r$/, "") }
    /^#+[ \t]/ {
      line = $0; sub(/^#+[ \t]+/, "", line)
      if (tolower(line) ~ /unreleased/) next
      if (!match(line, /[vV]?[0-9]+\.[0-9]+(\.[0-9]+)?([-+][0-9A-Za-z.-]+)?/)) next
      ver = substr(line, RSTART, RLENGTH); sub(/^[vV]/, "", ver)
      date = ""
      if (match(line, /[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/)) date = substr(line, RSTART, RLENGTH)
      print ver "\t" date
      if (++n >= 50) exit
    }' "$f"
}

# scan_release ROOT -> one record "VERSION<US>SOURCE<US>KIND<US>LABEL", or nothing.
#   KIND released: a manifest, VERSION file, git tag or CHANGELOG says this version exists.
#   KIND stage:    CLAUDE.md or README.md names the version being worked on now ("Current stage: v1.1 ...",
#                  "| v1.1 Hosting (current) |"). It has not shipped yet.
# Order: package manifest, Directory.Build.props, VERSION file, stated current stage, latest git tag, CHANGELOG.
scan_release() {
  local root="$1" v="" f
  if [ -f "$root/package.json" ]; then
    v="$(json_get version < "$root/package.json")"
    [ -n "$v" ] && { printf '%s\037package.json\037released\037\n' "$v"; return; }
  fi
  for f in pyproject.toml Cargo.toml Directory.Build.props VERSION; do
    [ -f "$root/$f" ] || continue
    v="$(awk -F'"' -v f="$f" '
      { sub(/\r$/, "") }
      f == "VERSION" { gsub(/[ \t]/, ""); print; exit }
      f == "Directory.Build.props" {
        if (match($0, /<(Version|VersionPrefix)>[^<]+</)) { s = substr($0, RSTART, RLENGTH); sub(/^<[^>]*>/, "", s); sub(/<$/, "", s); print s; exit }
        next
      }
      /^\[(project|package|tool\.poetry)\]/ { s = 1; next } /^\[/ { s = 0 }
      s && $1 ~ /^version[ \t]*=[ \t]*$/ { print $2; exit }' "$root/$f")"
    [ -n "$v" ] && { printf '%s\037%s\037released\037\n' "$v" "$f"; return; }
  done
  for f in CLAUDE.md README.md; do
    [ -f "$root/$f" ] || continue
    v="$(awk '
      { sub(/\r$/, ""); l = tolower($0) }
      l ~ /current[ \t]*(stage|version|release|milestone|phase)|\(current\)|\(in progress\)|currently (on|at|building)/ {
        if (!match($0, /[vV][0-9]+(\.[0-9]+)+|[0-9]+\.[0-9]+(\.[0-9]+)?/)) next
        ver = substr($0, RSTART, RLENGTH); label = substr($0, RSTART)
        sub(/^[vV]/, "", ver)
        gsub(/\*\*|`/, "", label); sub(/[ \t]*\|.*$/, "", label); sub(/[ \t]*\((current|in progress)\).*$/, "", label)
        sub(/[.;:,]([ \t].*)?$/, "", label); gsub(/^[ \t]+|[ \t]+$/, "", label)
        print ver "\037" label; exit
      }' "$root/$f")"
    [ -n "$v" ] && { printf '%s\037%s\037stage\037%s\n' "${v%%"$US"*}" "$f" "${v#*"$US"}"; return; }
  done
  if [ -d "$root/.git" ] && command -v git >/dev/null 2>&1; then
    v="$(git -C "$root" describe --tags --abbrev=0 2>/dev/null)"
    [ -n "$v" ] && { printf '%s\037git tag\037released\037\n' "${v#v}"; return; }
  fi
  v="$(scan_changelog "$root" | head -1 | cut -f1)"
  [ -n "$v" ] && printf '%s\037CHANGELOG\037released\037\n' "$v"
}

# version_cmp A B -> prints -1, 0 or 1 (numeric, dot by dot; leading v and suffixes ignored).
version_cmp() {
  awk -v a="$1" -v b="$2" 'BEGIN {
    sub(/^[vV]/, "", a); sub(/^[vV]/, "", b); sub(/[-+].*/, "", a); sub(/[-+].*/, "", b)
    na = split(a, x, "."); nb = split(b, y, "."); n = na > nb ? na : nb
    for (i = 1; i <= n; i++) { p = x[i] + 0; q = y[i] + 0; if (p > q) { print 1; exit } if (p < q) { print -1; exit } }
    print 0
  }'
}

# release_shipped VERSION: 0 shipped, 1 not yet. Uses REL_* (set by load_release). Shipped when a tag names
# it, the CHANGELOG lists it as released, a released version is at or past it, or the stage moved past it.
release_shipped() {
  local want="${1#v}" c
  want="${want#V}"
  [ -n "$want" ] || return 1
  if [ -d "$NSIT_PROJECT/.git" ] && command -v git >/dev/null 2>&1; then
    git -C "$NSIT_PROJECT" tag -l "$want" "v$want" 2>/dev/null | grep -q . && return 0
  fi
  case "$REL_HISTORY" in *"
$want	"*) return 0 ;; esac
  [ -n "$REL_VER" ] || return 1
  c="$(version_cmp "$REL_VER" "$want")"
  if [ "$REL_KIND" = stage ]; then [ "$c" = 1 ]; else [ "$c" != -1 ]; fi
}

# load_release: read the release once per run into REL_VER, REL_SRC, REL_KIND, REL_LABEL, REL_HISTORY.
load_release() {
  [ -z "${REL_LOADED:-}" ] || return 0
  REL_LOADED=1
  local r
  r="$(scan_release "$NSIT_PROJECT")"
  REL_VER="" REL_SRC="" REL_KIND="" REL_LABEL=""
  if [ -n "$r" ]; then
    IFS="$US" read -r REL_VER REL_SRC REL_KIND REL_LABEL <<EOF_REL
$r
EOF_REL
  fi
  REL_HISTORY="
$(scan_changelog "$NSIT_PROJECT")
"
}

# release_line: "1.1 (in progress: v1.1 Hosting and desktop app; from CLAUDE.md)" or "1.4.0 (from package.json)".
release_line() {
  load_release
  [ -n "$REL_VER" ] || return 0
  if [ "$REL_KIND" = stage ]; then
    printf '%s (in progress%s; from %s)' "$REL_VER" "${REL_LABEL:+: $REL_LABEL}" "$REL_SRC"
  else
    printf '%s (from %s)' "$REL_VER" "$REL_SRC"
  fi
}

# --- importers: they print entries as "@@@ <dir>/<id>.md" followed by the file's lines -------------------
# Placeholders @KEEP@ are filled by the writer with the existing entry's value, or now/today for a new one.

# gen_adrs ROOT FILES...: one awk run over every ADR.
gen_adrs() {
  local root="$1"; shift
  [ $# -gt 0 ] || return 0
  awk -v root="$root/" '
    function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
    function datein(s) { if (match(s, /[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/)) return substr(s, RSTART, RLENGTH); return "" }
    function slug(s) { s = tolower(s); gsub(/[^a-z0-9]+/, "-", s); s = substr(s, 1, 48); gsub(/^-+|-+$/, "", s); return s }
    function one(s) { gsub(/[\t\r]/, " ", s); return s }
    # "- **Status:** Agreed" / "* Status: Agreed" / "status: agreed" -> "status" and "Agreed"
    function field(line,   l) {
      l = line; gsub(/\*/, "", l); sub(/^[ \t]*[-+][ \t]+/, "", l)
      if (!match(l, /^[A-Za-z][A-Za-z ]*:/)) { fkey = ""; return }
      fkey = tolower(trim(substr(l, 1, RLENGTH - 1))); fval = trim(substr(l, RLENGTH + 1))
    }
    function reset() { title = date = status = deciders = decision = sec = ""; fm = 0 }
    { sub(/\r$/, "") }   # Windows line endings
    function emit(   rel, base, id, t, w, dest, st, n, i, kw, words, k) {
      if (file == "" || title == "") return
      rel = file; if (index(rel, root) == 1) rel = substr(rel, length(root) + 1)
      base = file; sub(/.*\//, "", base); sub(/\.md$/, "", base)
      id = slug("adr-" base)
      t = title; gsub(/\*\*|`/, "", t)
      sub(/^ADR[- ]?[0-9]+[ \t]*[:.)-]?[ \t]*/, "", t); sub(/^[0-9]+[.:)]?[ \t]+/, "", t); t = trim(t)
      if (tolower(t) ~ /^record(ing)? (the )?architecture decisions/) return
      st = tolower(status); gsub(/[^a-z ]/, " ", st); st = trim(st)
      w = st; sub(/ .*/, "", w)
      if (w ~ /^(superseded|deprecated|rejected|deferred|withdrawn|replaced|obsolete|retired|abandoned)$/) { dest = "archive"; st = w }
      else if (w ~ /^(proposed|draft|open|pending|discussion)$/ || st ~ /^in (progress|review)/) { dest = "rules"; st = "proposed" }
      else { dest = "rules"; st = "active" }
      if (date == "") date = datein(status)
      d = decision; gsub(/\*\*|__/, "", d); d = trim(d)
      if (d == "") d = t
      if (length(d) > 300) { d = substr(d, 1, 297); sub(/[ \t][^ \t]*$/, "", d); d = d "..." }
      n = split(tolower(t), words, /[^a-z0-9]+/); kw = ""; k = 0
      for (i = 1; i <= n && k < 4; i++) {
        if (length(words[i]) < 4 || words[i] ~ /^(with|from|into|that|this|when|than|then|them|they|will|should|over|under|instead|using|only|every|their|there|adr)$/) continue
        kw = kw (k ? "," : "") words[i]; k++
      }
      print "@@@ " dest "/" id ".md"
      print "---"
      print "id: " id
      print "kind: decision"
      print "rule: " one(t) ": " one(d)
      print "why: see " rel
      print "who: " (deciders != "" ? one(deciders) : "written in " rel)
      print "when: @KEEP@"
      print "dated: " (date != "" ? date : "@KEEP@")
      print "verified: @KEEP@"
      print "release: "
      print "release_base: "
      print "scope: task"
      print "paths: "
      print "task: " kw
      print "moment: "
      print "avoid: "
      print "expires_when: "
      print "anchors: " rel
      print "source: " rel
      print "origin: scan"
      print "status: " st
      print "---"
      print ""
      print one(t) ": " one(d)
    }
    FNR == 1 { emit(); reset(); file = FILENAME; if ($0 == "---") { fm = 1; next } }
    fm && $0 == "---" { fm = 0; next }
    fm {
      field($0)
      if (fkey == "date" && date == "") date = datein(fval)
      if (fkey == "status" && status == "") status = fval
      if (fkey == "deciders" && deciders == "") deciders = fval
      if (fkey == "title" && title == "") title = fval
      next
    }
    /^```/ { code = !code; next }
    code { next }
    /^# / && title == "" { title = trim(substr($0, 3)); next }
    /^#+[ \t]/ {
      h = tolower($0); sec = ""
      if (h ~ /status/) sec = "status"
      else if (h ~ /decision/ && h !~ /drivers|deciders/) sec = (decision == "" ? "decision" : "")
      else if (h ~ /deciders/) sec = "deciders"
      next
    }
    {
      field($0)
      if (fkey == "date" && date == "") { date = datein(fval); next }
      if (fkey == "status" && status == "") { status = fval; next }
      if (fkey == "deciders" && deciders == "") { deciders = fval; next }
      t = trim($0)
      if (t == "") next
      if (sec == "status" && status == "") status = t
      else if (sec == "deciders" && deciders == "") deciders = t
      else if (sec == "decision" && length(decision) < 300) { sub(/^[-*+][ \t]+/, "", t); decision = trim(decision " " t) }
    }
    END { emit() }' "$@"
}

# gen_terms ROOT FILES...: every entry under a Glossary / Terminology / Definitions / Terms / Vocabulary
# heading, in one awk run. Understands:
#   - **Term**: meaning       **Term** - meaning       - Term: meaning
#   | Term | meaning |        Term  (next line) : meaning
gen_terms() {
  local root="$1"; shift
  [ $# -gt 0 ] || return 0
  awk -v root="$root/" '
    function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
    function clean(t) { gsub(/[*`_]/, "", t); return trim(t) }
    function slug(s) { s = tolower(s); gsub(/[^a-z0-9]+/, "-", s); s = substr(s, 1, 48); gsub(/^-+|-+$/, "", s); return s }
    function emit(t, m,   rel, id) {
      t = clean(t); m = trim(m); gsub(/[\t\r]/, " ", m)
      if (t == "" || m == "" || length(t) > 60) return
      id = slug("term-" t)
      if (id == "term" || seen[id]++) return
      rel = FILENAME; if (index(rel, root) == 1) rel = substr(rel, length(root) + 1)
      print "@@@ terms/" id ".md"
      print "---"
      print "id: " id
      print "kind: term"
      print "term: " t
      print "means: " m
      print "aka: "
      print "why: "
      print "who: written in " rel
      print "when: @KEEP@"
      print "dated: @KEEP@"
      print "verified: @KEEP@"
      print "anchors: " rel
      print "source: " rel ":" FNR
      print "origin: scan"
      print "status: active"
      print "---"
      print ""
      print t ": " m
    }
    { sub(/\r$/, "") }   # Windows line endings
    FNR == 1 { inside = 0; prev = "" }
    /^#+[ \t]/ {
      lvl = index($0, " ") - 1
      if (inside && lvl <= level) inside = 0
      h = tolower($0)
      if (h ~ /(glossary|terminology|definitions|vocabulary|[^a-z]terms([^a-z]|$))/) { inside = 1; level = lvl }
      prev = ""; next
    }
    !inside { next }
    /^[ \t]*\|/ {
      n = split($0, c, "|")
      if (n >= 4) { t = trim(c[2]); m = trim(c[3]) } else next
      if (t ~ /^:?-+:?$/ || tolower(clean(t)) ~ /^(term|name|word|concept)$/) next
      emit(t, m); next
    }
    /^:[ \t]/ { if (prev != "") { m = $0; sub(/^:[ \t]+/, "", m); emit(prev, m) } prev = ""; next }
    {
      line = $0; sub(/^[ \t]*[-*+][ \t]+/, "", line)
      if (match(line, /^\*\*[^*]+\*\*/)) {
        t = substr(line, 3, RLENGTH - 4); m = substr(line, RLENGTH + 1)
        sub(/^[ \t]*(:|-|=)[ \t]*/, "", m); sub(/^:[ \t]*/, "", m)
        emit(t, m); prev = ""; next
      }
      if (line != $0 && match(line, /^[^:]{1,60}:[ \t]/)) {
        emit(substr(line, 1, RLENGTH - 2), substr(line, RLENGTH + 1)); prev = ""; next
      }
      prev = (trim($0) != "" && $0 !~ /^[ \t]*[-*+][ \t]/) ? trim($0) : ""
    }' "$@"
}

# write_generated < stream: write the importers' entries into the store, in one awk run.
#   - An entry the person made (its `source` is not the same file) is never overwritten.
#   - A term the person archived is not brought back.
#   - An ADR entry follows its ADR: changed text is updated, a superseded ADR moves to the archive.
#   - A file is written only when its content changes, so git diffs stay quiet.
# Prints one line per change: "new|updated|moved <kind> <status> <id> <old path or ->" and "rm <path>".
write_generated() {
  awk -v dir="$NSIT_DIR" -v now="$(nsit_now)" -v today="$(nsit_today)" '
    function readf(p,   line, c, r) {
      c = ""; while ((r = (getline line < p)) > 0) c = c line "\n"
      close(p); return (r < 0) ? "\001" : c
    }
    function val(c, k,   n, i, a) {
      n = split(c, a, "\n")
      for (i = 2; i <= n && a[i] != "---"; i++) if (index(a[i], k ": ") == 1) return substr(a[i], length(k) + 3)
      return ""
    }
    function srcfile(s) { sub(/:[0-9]+$/, "", s); return s }
    function flush(   id, dest, kind, old, oldc, d, c, n, i, a, out, st) {
      if (path == "") return
      id = path; sub(/^.*\//, "", id); sub(/\.md$/, "", id)
      dest = path; sub(/\/.*$/, "", dest)
      kind = val(body, "kind"); st = val(body, "status")
      old = ""; oldc = ""
      split("rules terms logic archive", ds, " ")
      for (i = 1; i <= 4; i++) { c = readf(dir "/" ds[i] "/" id ".md"); if (c != "\001") { old = ds[i]; oldc = c; break } }
      if (old != "") {
        if (srcfile(val(oldc, "source")) != srcfile(val(body, "source"))) return
        if (kind == "term" && old == "archive") return
      }
      n = split(body, a, "\n"); out = ""
      for (i = 1; i < n; i++) {
        if (a[i] ~ /^(when|dated|verified): @KEEP@$/) {
          k = a[i]; sub(/:.*/, "", k)
          v = (old != "") ? val(oldc, k) : ""
          if (v == "") v = (k == "when") ? now : today
          a[i] = k ": " v
        }
        out = out a[i] "\n"
      }
      if (old == dest && oldc == out) return
      printf "%s", out > (dir "/" path); close(dir "/" path)
      if (old != "" && old != dest) { print "rm " dir "/" old "/" id ".md"; print "moved " kind " " st " " id }
      else print (old == "" ? "new" : "updated") " " kind " " st " " id
    }
    /^@@@ / { flush(); path = substr($0, 5); body = ""; next }
    { body = body $0 "\n" }
    END { flush() }'
}
