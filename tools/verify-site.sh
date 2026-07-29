#!/usr/bin/env bash
# verify-site.sh — "did everything actually work?" checker for the PleX docs site.
# Checks: local files, hero image, build sanity, git state, LIVE site.
# Usage: bash tools/verify-site.sh   (add --skip-live to skip network checks)
FAILS=0
SKIP_LIVE=0
[ "${1:-}" = "--skip-live" ] && SKIP_LIVE=1
ok()   { printf '  [OK]  %s\n' "$1"; }
bad()  { printf '  [FAIL] %s\n' "$1"; FAILS=$((FAILS+1)); }
warn() { printf '  [warn] %s\n' "$1"; }
hdr()  { printf '\n== %s ==\n' "$1"; }
hint() { printf '         -> %s\n' "$1"; }
FILES=(
  ".github/workflows/pages.yml"
  ".gitignore"
  "tools/build-manifest.sh"
  "tools/news.sh"
  ".docs/Docs.PleX.html"
  ".docs/README.md"
  ".docs/Overview.md"
  ".docs/index.md"
  ".docs/news/README.md"
  ".docs/news/2026-07-29-news-and-comments-are-live.md"
  ".docs/news/2026-07-16-nude-sdk-joins-plex.md"
  ".docs/news/2026-07-08-the-future-of-ads-shouldnt-interrupt-us.md"
  ".docs/news/ad-split-attention-vs-value.png"
  "SETUP-PAGES-NEWS.md"
)
[ -d .docs ] || { echo "ERROR: run from the root of your PleX clone (no .docs here)."; exit 1; }

hdr "1/5  local files"
missing=0
for f in "${FILES[@]}"; do
  if [ -f "$f" ]; then ok "$f"; else bad "MISSING: $f"; missing=1; fi
done
[ "$missing" -eq 1 ] && hint "re-run: bash apply-plex-site.sh"

hdr "2/5  hero image"
IMG=".docs/news/ad-split-attention-vs-value.png"
if [ -f "$IMG" ]; then
  size=$(wc -c < "$IMG")
  magic=$(head -c 8 "$IMG" | tr -d '\0\377')
  case "$magic" in
    *PNG*) ok "valid PNG, $size bytes" ;;
    *)     bad "$IMG is not a PNG (magic bytes wrong)" ;;
  esac
  [ "$size" -lt 100000 ] && warn "image seems small ($size bytes) — expected ~2.2 MB"
fi
grep -q "ad-split-attention-vs-value.png" .docs/news/2026-07-08-the-future-of-ads-shouldnt-interrupt-us.md \
  && ok "hero image referenced in the ads article post" \
  || bad "ads article doesn't reference the hero image"

hdr "3/5  build sanity"
if bash tools/build-manifest.sh .docs >/dev/null 2>&1; then
  ok "manifest builds"; grep -c '"2026-07-' .docs/manifest.json >/dev/null && ok "manifest lists your posts"
  rm -f .docs/manifest.json
else
  bad "tools/build-manifest.sh failed to run"
fi

hdr "4/5  git state"
dirty=$(git status --porcelain -- .docs tools .github .gitignore SETUP-PAGES-NEWS.md 2>/dev/null)
if [ -z "$dirty" ]; then
  ok "everything committed — $(git log --oneline -1)"
else
  bad "uncommitted/untracked changes remain:"
  printf '%s\n' "$dirty" | head -10 | sed 's/^/         /'
  hint "run: git add -A && git commit -m \"finish pages update\""
fi
if git fetch --quiet origin 2>/dev/null || git fetch --quiet origin main 2>/dev/null; then
  ahead=$(git rev-list --count origin/main..HEAD 2>/dev/null || echo "?")
  if [ "$ahead" = "0" ]; then ok "pushed — local matches origin/main"
  else bad "local is $ahead commit(s) AHEAD of origin/main"; hint "run: git push"; fi
else
  warn "couldn't reach origin to compare (offline/auth) — skipping push check"
fi

hdr "5/5  live site"
if [ "$SKIP_LIVE" = "1" ]; then
  warn "--skip-live given, skipping"
else
  fc() { curl -s -o /dev/null -w "%{http_code}" --max-time 15 "$1"; }
  u="https://raw.githubusercontent.com/pfn000/PleX/main/.docs/news/2026-07-08-the-future-of-ads-shouldnt-interrupt-us.md"
  [ "$(fc "$u")" = "200" ] && ok "news post exists on GitHub main (push worked)" \
    || bad "news post NOT on GitHub main — your push hasn't landed"

  u="https://pfn000.github.io/PleX/Docs.PleX.html"
  body=$(curl -s --max-time 15 "$u")
  case "$body" in
    *newslist*) ok "NEW docs shell is live (has NEWS sidebar)" ;;
    *PLEX*)     bad "site serves the OLD shell"; hint "Settings -> Pages -> Source: 'GitHub Actions', then check Actions tab" ;;
    *)          bad "Docs.PleX.html not reachable on Pages"; hint "flip Pages source to 'GitHub Actions' + check Actions tab" ;;
  esac

  u="https://pfn000.github.io/PleX/manifest.json"
  [ "$(fc "$u")" = "200" ] && ok "manifest.json deployed (new workflow artifact live)" \
    || bad "manifest.json missing on live site — Actions deploy hasn't run/succeeded"

  u="https://pfn000.github.io/PleX/news/ad-split-attention-vs-value.png"
  [ "$(fc "$u")" = "200" ] && ok "hero image live on the site" \
    || bad "hero image NOT live (404) — move the Gemini png to .docs/news/, commit, push"

  u="https://pfn000.github.io/PleX/"
  root=$(curl -s --max-time 15 "$u")
  case "$root" in
    *Docs.PleX.html*) ok "site root redirects into the docs app (index.html shim works)" ;;
    *)                warn "site root doesn't look like the redirect shim — open $u in a browser" ;;
  esac
fi

hdr "SUMMARY"
if [ "$FAILS" = "0" ]; then
  echo "  ALL GREEN."
  echo "  Site:    https://pfn000.github.io/PleX/"
  echo "  News:    https://pfn000.github.io/PleX/#news"
  echo "  Article: https://pfn000.github.io/PleX/#news/2026-07-08-the-future-of-ads-shouldnt-interrupt-us"
else
  echo "  $FAILS problem(s) found — see [FAIL] lines above, each has a -> fix hint."
fi
grep -q 'categoryId: "PASTE_CATEGORY_ID_HERE"' .docs/Docs.PleX.html 2>/dev/null \
  && warn "comments not wired yet (giscus category id still placeholder — SETUP-PAGES-NEWS.md step 3)" \
  || ok "giscus category id filled in (comments should be live)"
