#!/usr/bin/env bash
# news.sh — create a dated NEWS post skeleton, ready for `cat` editing.
#
# Usage:
#   bash tools/news.sh "My Post Title"
#
# What you get:
#   .docs/news/<today>-my-post-title.md   with a "# My Post Title" heading.
#
# Then edit it with anything — even plain cat:
#   cat >> .docs/news/<today>-my-post-title.md << 'EOF'
#   more lines...
#   EOF
#
# Publish:
#   git add .docs && git commit -m "news: my post title" && git push
#
# The Pages workflow rebuilds the site and your post appears under NEWS.
# Only people with push access to this repo can publish — that means only you.
set -euo pipefail
cd "$(dirname "$0")/.."

title="${1:?usage: bash tools/news.sh \"Post title\"}"
date_str="$(date +%F)"
slug="$(printf '%s' "$title" \
  | tr '[:upper:]' '[:lower:]' \
  | sed -E 's/[^a-z0-9]+/-/g; s/^-+//; s/-+$//' \
  | cut -c1-60)"
file=".docs/news/${date_str}-${slug}.md"

if [ -e "$file" ]; then
  echo "already exists: $file" >&2
  exit 1
fi

cat > "$file" <<EOF
# ${title}

Write the news here. Full markdown works: **bold**, \`code\`, lists, tables, links, blockquotes.

EOF

echo "created: $file"
echo "publish: git add .docs && git commit -m \"news: ${slug}\" && git push"
