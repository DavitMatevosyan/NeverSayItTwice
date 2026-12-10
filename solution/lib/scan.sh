# shellcheck shell=bash
# Read what a project already states about itself: its release, its release history, its glossary and its
# decision records (ADRs). Plain bash 3.2 + POSIX awk. Reads only a short, fixed list of files and folders,
# never the whole tree, so it stays fast on a big monolith. Reads, never writes: `nsit scan` does the writing.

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

# scan_release ROOT -> "VERSION<TAB>SOURCE" for the project's current release, or nothing.
# Order: package manifest, VERSION file, latest git tag, newest released CHANGELOG heading.
scan_release() {
  local root="$1" v=""
  if [ -f "$root/package.json" ]; then
    v="$(json_get version < "$root/package.json")"
    [ -n "$v" ] && { printf '%s\tpackage.json\n' "$v"; return; }
  fi
  local f
  for f in pyproject.toml Cargo.toml; do
    [ -f "$root/$f" ] || continue
    v="$(awk -F'"' '/^\[(project|package|tool\.poetry)\]/ { s = 1; next } /^\[/ { s = 0 } s && $1 ~ /^version[ \t]*=[ \t]*$/ { print $2; exit }' "$root/$f")"
    [ -n "$v" ] && { printf '%s\t%s\n' "$v" "$f"; return; }
  done
  if [ -f "$root/VERSION" ]; then
    v="$(head -1 "$root/VERSION" | tr -d ' \t\r')"
    [ -n "$v" ] && { printf '%s\tVERSION\n' "$v"; return; }
  fi
  if command -v git >/dev/null 2>&1 && [ -d "$root/.git" ]; then
    v="$(git -C "$root" describe --tags --abbrev=0 2>/dev/null)"
    [ -n "$v" ] && { printf '%s\tgit tag\n' "$v"; return; }
  fi
  v="$(scan_changelog "$root" | head -1 | cut -f1)"
  [ -n "$v" ] && printf '%s\tCHANGELOG\n' "$v"
}

scan_changelog_file() { ls "$1"/CHANGELOG.md "$1"/CHANGELOG "$1"/CHANGES.md "$1"/HISTORY.md 2>/dev/null | head -1; }

# scan_changelog ROOT -> "VERSION<TAB>DATE" per released version, newest first (Unreleased left out).
# Understands "## [1.2.0] - 2024-05-01", "## 1.2.0 (2024-05-01)", "## v1.2.0 - 2024-05-01" and the like.
scan_changelog() {
  local f
  f="$(scan_changelog_file "$1")"
  [ -n "$f" ] || return 0
  awk '
    /^#+[ \t]/ {
      line = $0; sub(/^#+[ \t]+/, "", line)
      if (tolower(line) ~ /unreleased/) next
      if (!match(line, /[vV]?[0-9]+\.[0-9]+(\.[0-9]+)?([-+][0-9A-Za-z.-]+)?/)) next
      ver = substr(line, RSTART, RLENGTH); sub(/^[vV]/, "", ver)
      date = ""
      if (match(line, /[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/)) date = substr(line, RSTART, RLENGTH)
      print ver "\t" date
    }' "$f" | head -50
}

# version_ge A B: true if version A >= B (numeric, dot by dot; leading v ignored; suffixes ignored).
version_ge() {
  awk -v a="$1" -v b="$2" 'BEGIN {
    sub(/^[vV]/, "", a); sub(/^[vV]/, "", b); sub(/[-+].*/, "", a); sub(/[-+].*/, "", b)
    na = split(a, x, "."); nb = split(b, y, "."); n = na > nb ? na : nb
    for (i = 1; i <= n; i++) { p = x[i] + 0; q = y[i] + 0; if (p > q) exit 0; if (p < q) exit 1 }
    exit 0
  }'
}

# release_shipped ROOT VERSION: 0 shipped, 1 not yet. Shipped when a tag names it, the CHANGELOG lists it as
# released, or the current release is at or past it.
release_shipped() {
  local root="$1" want="${2#v}" cur
  want="${want#V}"
  [ -n "$want" ] || return 1
  if command -v git >/dev/null 2>&1 && [ -d "$root/.git" ]; then
    git -C "$root" tag -l "$want" "v$want" 2>/dev/null | grep -q . && return 0
  fi
  scan_changelog "$root" | cut -f1 | grep -qxF "$want" && return 0
  cur="$(scan_release "$root" | cut -f1)"
  [ -n "$cur" ] && version_ge "$cur" "$want" && return 0
  return 1
}

# scan_glossary FILE -> "TERM<TAB>MEANING<TAB>LINE" for each entry under a Glossary / Terminology /
# Definitions / Terms / Vocabulary heading. Understands:
#   - **Term**: meaning       **Term** - meaning       - Term: meaning
#   | Term | meaning |        Term  (next line) : meaning
scan_glossary() {
  awk '
    function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
    function clean(t) { gsub(/[*`_]/, "", t); return trim(t) }
    function emit(t, m) {
      t = clean(t); m = trim(m)
      if (t == "" || m == "" || length(t) > 60) return
      gsub(/\t/, " ", m); print t "\t" m "\t" NR
    }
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
    }' "$1"
}

# ADR folders, the common layouts (adr-tools, MADR, log4brains).
scan_adr_files() {
  local root="$1" d
  for d in docs/adr docs/adrs docs/decisions doc/adr doc/adrs doc/decisions adr adrs decisions \
           docs/architecture/decisions architecture/decisions; do
    [ -d "$root/$d" ] || continue
    ls "$root/$d"/*.md 2>/dev/null | grep -viE '/(readme|index|template|adr-template|0000-[^/]*template[^/]*)\.md$'
  done | head -200
}

# scan_adr FILE -> one line: TITLE<TAB>DATE<TAB>STATUS<TAB>DECISION<TAB>DECIDERS
scan_adr() {
  awk '
    function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
    function datein(s) { if (match(s, /[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/)) return substr(s, RSTART, RLENGTH); return "" }
    NR == 1 && $0 == "---" { fm = 1; next }
    fm && $0 == "---" { fm = 0; next }
    fm {
      k = tolower($0)
      if (k ~ /^date:/ && date == "") date = datein($0)
      if (k ~ /^status:/ && status == "") { status = $0; sub(/^[^:]*:[ \t]*/, "", status) }
      if (k ~ /^deciders:/) { deciders = $0; sub(/^[^:]*:[ \t]*/, "", deciders) }
      if (k ~ /^title:/ && title == "") { title = $0; sub(/^[^:]*:[ \t]*/, "", title) }
      next
    }
    /^# / && title == "" { title = substr($0, 3); next }
    /^#+[ \t]/ {
      h = tolower($0); sec = ""
      if (h ~ /status/) sec = "status"
      else if (h ~ /decision/ && h !~ /drivers/) sec = "decision"
      else if (h ~ /deciders/) sec = "deciders"
      next
    }
    {
      l = tolower($0); sub(/^[ \t]*[-*][ \t]*/, "", l)
      if (date == "" && l ~ /^date[ \t]*:/) date = datein($0)
      if (status == "" && l ~ /^status[ \t]*:/) { status = $0; sub(/^[^:]*:[ \t]*/, "", status) }
      if (deciders == "" && l ~ /^deciders[ \t]*:/) { deciders = $0; sub(/^[^:]*:[ \t]*/, "", deciders) }
      t = trim($0)
      if (t == "") { if (sec == "decision" && decision != "") sec = "done"; next }
      if (sec == "status" && status == "") status = t
      else if (sec == "deciders" && deciders == "") deciders = t
      else if (sec == "decision" && length(decision) < 300) decision = trim(decision " " t)
      if (date == "" && sec == "status") date = datein(t)
    }
    END {
      if (date == "") date = datein(status)
      gsub(/\t/, " ", title); gsub(/\t/, " ", decision)
      sub(/^[0-9]+[.:)]?[ \t]+/, "", title); sub(/^ADR[- ]?[0-9]+[: -]+/, "", title)
      sub(/[ \t]*[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9].*$/, "", status)
      gsub(/[*_`]/, "", status)
      if (decision == "") decision = title
      if (length(decision) > 300) decision = substr(decision, 1, 297) "..."
      print trim(title) "\t" date "\t" tolower(trim(status)) "\t" decision "\t" trim(deciders)
    }' "$1"
}
