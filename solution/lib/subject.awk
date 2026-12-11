# subject.awk: are two texts about the same subject? Shared by `nsit add`, `nsit tidy`, the session start and
# the UserPromptSubmit hook. Plain POSIX awk (mawk, gawk, BSD awk). Include it before the program.
#
# Two texts are on the same subject when they share most of their key words (lowercased, stop words and
# words under 3 letters left out), or when each names a tool from the same family (npm / pnpm / yarn, jest /
# vitest, ...): "use npm" and "we switched to pnpm" are about the same choice, though they share no word.

function subj_init(   i, n, f, a, w, s) {
  if (SUBJ_READY) return
  SUBJ_READY = 1
  s = "the a an and or but if then than to of in on at by for from with into onto via per as is are was were be been " \
      "being it its this that these those there here we us our you your they them their i me my he she his her " \
      "do does did done don dont doesnt not no never always only also just all any each every some more most " \
      "use uses used using must should shall can could will would may might need needs please let lets ok okay " \
      "when while before after until unless since because so instead rather about over under again keep make " \
      "made want like way thing things one two first new old now still yet very really get got go going " \
      "file files run runs running work works"
  n = split(s, a, " ")
  for (i = 1; i <= n; i++) SUBJ_STOP[a[i]] = 1
  f = "npm pnpm yarn bun|jest vitest mocha jasmine ava|webpack vite rollup esbuild parcel turbopack " \
      "|eslint biome oxlint tslint|prettier dprint|pip poetry uv pipenv conda pdm|pytest unittest nose " \
      "|mysql postgres postgresql sqlite mariadb mongodb mongo dynamodb mssql|redis memcached valkey " \
      "|docker podman|react vue svelte angular solid preact|express fastify koa hono nestjs " \
      "|tabs spaces|rest graphql grpc trpc|merge rebase squash|moment dayjs luxon datefns" \
      "|axios fetch ky got|xunit nunit mstest|efcore dapper nhibernate|camelcase snakecase kebabcase pascalcase" \
      "|gradle maven|cargo|npx pnpx bunx|github gitlab bitbucket|circleci jenkins travis|terraform pulumi " \
      "|playwright cypress selenium puppeteer|tailwind bootstrap bulma|zod yup joi valibot"
  n = split(f, a, "|")
  for (i = 1; i <= n; i++) { split(a[i], w, " "); for (s in w) if (w[s] != "") SUBJ_FAMILY[w[s]] = i }
}

# subj_words(text, set): fill set with the text's key words; returns how many.
function subj_words(text, set,   n, i, a, w, k) {
  subj_init()
  split("", set)
  text = tolower(text)
  gsub(/date-fns/, "datefns", text); gsub(/ef core/, "efcore", text)
  gsub(/[^a-z0-9_]+/, " ", text)
  n = split(text, a, " "); k = 0
  for (i = 1; i <= n; i++) {
    w = a[i]
    if (length(w) < 3 || (w in SUBJ_STOP) || w ~ /^[0-9]+$/) continue
    # Plural to singular, so "migrations" and "migration" match; tool names (postgres, redis) stay as they are.
    if (!(w in SUBJ_FAMILY) && length(w) > 4 && w ~ /s$/ && w !~ /(ss|us|is)$/) w = substr(w, 1, length(w) - 1)
    if (!(w in set)) { set[w] = 1; k++ }
  }
  return k
}

# subj_score(a, b): how alike two key-word sets are: 0..1 (shared words over the smaller set), and SUBJ_SHARED
# is set to the number of shared words. SUBJ_FAMILY_HIT is 1 when both name a tool of the same family.
function subj_score(A, B,   w, na, nb, sh, fa) {
  na = 0; nb = 0; sh = 0; SUBJ_FAMILY_HIT = 0
  for (w in A) { na++; if (w in B) sh++; if (w in SUBJ_FAMILY) fa[SUBJ_FAMILY[w]] = 1 }
  for (w in B) { nb++; if ((w in SUBJ_FAMILY) && (SUBJ_FAMILY[w] in fa)) SUBJ_FAMILY_HIT = 1 }
  SUBJ_SHARED = sh
  if (na == 0 || nb == 0) return 0
  return sh / (na < nb ? na : nb)
}

# subj_same(a, b): same subject: most key words shared (at least 60% of the smaller set, and 2 words unless a
# set has only one), or a tool of the same family on both sides.
function subj_same(A, B,   r) {
  r = subj_score(A, B)
  if (SUBJ_FAMILY_HIT) return 1
  return (r >= 0.6 && (SUBJ_SHARED >= 2 || r == 1))
}

# subj_dup(a, b): saying the same thing: the same key words, or nearly (80% of the larger set).
function subj_dup(A, B,   w, na, nb, sh) {
  na = 0; nb = 0; sh = 0
  for (w in A) { na++; if (w in B) sh++ }
  for (w in B) nb++
  if (na == 0 || nb == 0) return 0
  return sh / (na > nb ? na : nb) >= 0.8
}
