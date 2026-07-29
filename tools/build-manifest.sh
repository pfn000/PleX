#!/usr/bin/env bash
# build-manifest.sh — generate .docs/manifest.json for the docs site.
#
# The manifest lists:
#   sections: every markdown file directly in .docs/           (A-Z)
#   news:     every post in .docs/news/  (newest first, dated posts before undated)
#
# It runs automatically in the Pages workflow on every push — you normally
# never need to run it by hand. If you do:
#
#   bash tools/build-manifest.sh .docs
#
set -euo pipefail

DOCS="${1:-.docs}"
NEWS_DIR="$DOCS/news"

json_escape() {
  local s="$1"
  s="${s//\\/\\\\}"
  s="${s//\"/\\\"}"
  printf '%s' "$s"
}

# stdin: one filename per line -> stdout: "a","b","c"
emit_list() {
  local first=1 line
  while IFS= read -r line; do
    [ -z "$line" ] && continue
    if [ "$first" -eq 1 ]; then first=0; else printf ','; fi
    printf '"%s"' "$(json_escape "$line")"
  done
}

sections="$(find "$DOCS" -maxdepth 1 -type f -iname '*.md' -exec basename {} \; | LC_ALL=C sort | emit_list)"

dated=""
undated=""
if [ -d "$NEWS_DIR" ]; then
  all_news="$(find "$NEWS_DIR" -maxdepth 1 -type f -iname '*.md' ! -iname 'README.md' ! -iname 'index.md' -exec basename {} \; | LC_ALL=C sort -r)"
  dated="$(printf '%s\n' "$all_news" | grep -E '^[0-9]{4}-[0-9]{2}-[0-9]{2}-' | emit_list || true)"
  undated="$(printf '%s\n' "$all_news" | grep -vE '^[0-9]{4}-[0-9]{2}-[0-9]{2}-' | emit_list || true)"
fi

news="$dated"
if [ -n "$dated" ] && [ -n "$undated" ]; then
  news="$dated,$undated"
elif [ -n "$undated" ]; then
  news="$undated"
fi

printf '{\n  "generated": "%s",\n  "sections": [%s],\n  "news": [%s]\n}\n' \
  "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$sections" "$news" > "$DOCS/manifest.json"

echo "wrote $DOCS/manifest.json"
