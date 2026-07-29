# SETUP: Fix Pages + Add NEWS + Add Comments

This update makes the docs site deploy correctly on GitHub Pages, adds a
**NEWS** feed you post to with a single `cat` command, and adds a comment
box under every post (backed by GitHub Discussions, so comments also work
as messages you get notified about).

Only **you** can publish news — posts are files in this repo, and only
people with push access (just you) can add them. Everyone else can comment.

---

## Step 0 — Commit and push these new files

```bash
cd PleX   # your clone of the repo

git add .github/workflows/pages.yml \
        .docs/Docs.PleX.html .docs/README.md .docs/Overview.md .docs/index.md \
        .docs/news tools .gitignore SETUP-PAGES-NEWS.md

git commit -m "Pages: fix deploy from /.docs, add NEWS feed + comments"
git push
```

## Step 1 — Point Pages at the new workflow (one time, ~30 seconds)

The docs live in `/.docs` — a **hidden dot-folder**. GitHub's classic
"Deploy from branch" option can only serve `/` or `/docs`, never a
dot-folder. That's why the site was stuck on a March 2026 deploy:
nothing could see the content anymore.

1. Go to **<https://github.com/pfn000/PleX/settings/pages>**
2. Under **Build and deployment → Source**, pick **GitHub Actions**
   (instead of "Deploy from branch").
3. Done. Within ~1 minute of your push, check the
   **[Actions tab](https://github.com/pfn000/PleX/actions)** — a green
   "Deploy docs site to GitHub Pages" run means it's live.
4. Visit **<https://pfn000.github.io/PleX/>** — it redirects into the site.
   **<https://pfn000.github.io/PleX/#news>** shows the NEWS page.

> If the Actions run fails with a "Get Pages site failed" error, the Source
> switch in step 2 wasn't saved yet — set it and re-run the workflow
> (Actions → the failed run → "Re-run jobs").

## Step 2 — Post news from the terminal with `cat`

One markdown file in `.docs/news/` = one post. Named with the date:

```bash
cd PleX

cat > .docs/news/$(date +%F)-my-first-update.md << 'EOF'
# My First Update

Write whatever you want. **Full markdown works** — `code`, lists,
tables, links, blockquotes. The first "# heading" is the title,
the first paragraph is the preview on the NEWS index.
EOF

git add .docs && git commit -m "news: my first update" && git push
```

Or let the helper script write the skeleton, then fill it in:

```bash
bash tools/news.sh "My First Update"
```

Rules (kept deliberately simple — no front matter, no config):

- File must be in `.docs/news/`, named `YYYY-MM-DD-any-slug.md`
- First `# heading` → post title on the site
- First normal paragraph → excerpt on the NEWS index
- `README.md` / `index.md` inside `news/` are ignored
- Backdating works — the date in the filename is what's shown and sorted on

## Step 3 — Turn on comments (one time, ~2 minutes)

Comments run on **giscus**, which stores threads in your repo's Discussions.
Free, no ads, no tracker, and you moderate everything from GitHub.

1. **Enable Discussions:**
   <https://github.com/pfn000/PleX/settings> → General → Features →
   check **Discussions**. (GitHub creates an "Announcements" category
   by default — keep it.)
2. **Install the giscus app:** go to <https://github.com/apps/giscus> →
   Install → choose **Only select repositories** → `pfn000/PleX`.
3. **Get your config:** open <https://giscus.app>, scroll to
   **Configuration**, enter `pfn000/PleX` as the repo, and set
   **Discussion Category → Announcements**. The tool shows a generated
   `<script>` block — copy the `data-category-id` value from it.
4. **Paste it into the site:** in `.docs/Docs.PleX.html`, find:

   ```js
   categoryId: "PASTE_CATEGORY_ID_HERE",
   ```

   and replace the placeholder with your real category id (starts with
   `DIC_...`). The repo and repo-id are already filled in for you.

   ```bash
   git add .docs/Docs.PleX.html
   git commit -m "wire up giscus comments"
   git push
   ```

5. Open any news post on the site → the comment box loads. First comment
   on a post auto-creates its Discussion thread; you get a GitHub
   notification for every comment.

> Using the **Announcements** category on purpose: random visitors can't
> create threads in it directly on GitHub — new threads can only be made
> by you or by the giscus bot (i.e. through the comment box on your site).

## Who can do what (the permissions model)

| Action | Who |
|---|---|
| Publish / edit / delete news posts | **Only you** (repo push access) |
| Comment under posts | Anyone with a free GitHub account |
| Message you | Anyone — Discussions "New discussion" or the email link in the sidebar |
| Moderate / delete comments | You, from the repo's Discussions tab |

## Troubleshooting

- **Site didn't update after a push** — Pages caches ~10 minutes; also check
  the Actions tab for a green run. Hard-refresh with Ctrl+Shift+R.
- **A page says "no section named ..."** — that link points at a file that
  doesn't exist in `/.docs`. Check the filename casing (links are
  case-sensitive on the web).
- **Comments box says "not wired up yet"** — finish Step 3 (category id).
- **I want to redeploy without changing anything** — Actions tab →
  "Deploy docs site to GitHub Pages" → Run workflow.

## Cleanup opportunities noticed while in here (optional)

- `Origin.md` and `Origins.md` are identical duplicates →
  `git rm .docs/Origins.md` keeps the sidebar tidy.
- `.github/CODEOF CONDUCT.md` (with a space) duplicates
  `CODE_OF_CONDUCT.md` → safe to remove.
- Once the site is verified live, the repo description "site is broken"
  can go: `gh repo edit pfn000/PleX --description "a brand-new programming language built for direct intent commands — docs + news at pfn000.github.io/PleX"`
