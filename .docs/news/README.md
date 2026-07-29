# news/ — how posting works

One markdown file = one news post. That's the whole system.

## File naming

```
YYYY-MM-DD-post-slug.md
```

- The date prefix sets the displayed date and the ordering (newest first).
- The first `# heading` in the file becomes the post title on the site.
- The first normal paragraph becomes the preview excerpt on the NEWS index.
- **Images work** — put the image file in this folder next to the post and reference it by plain filename, e.g. `![alt text](ad-split-attention-vs-value.png)`. The first image is also used as the post's card banner on the NEWS index.
- `README.md` and `index.md` in this folder are ignored (this file is proof).

## Post straight from the terminal with cat

```bash
cd PleX   # wherever your clone lives

cat > .docs/news/$(date +%F)-my-update.md << 'EOF'
# My Update

Everything you want to say. **Markdown works** — code, lists, tables, links.
EOF

git add .docs && git commit -m "news: my update" && git push
```

Or generate the skeleton (then edit with cat, nano, whatever):

```bash
bash tools/news.sh "My Update"
```

Within a minute or two of the push, the post shows up at
`https://pfn000.github.io/PleX/` under **NEWS**, with a comment box under it.

## Who can post

Only people with push access to this repo — which is only you (@pfn000).
Visitors can comment and react under each post via GitHub sign-in; every
comment lands in the repo's Discussions tab where you can reply or moderate.
