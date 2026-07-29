# PlexCode Docs Source

This folder is the official docs source for the PlexCode website.

> Hi so this Docs folder is a bit scrambled so I will be working on making a working docs page, plus I will posting updates on my site and on here.

## Contents

- `Docs.PleX.html` — the docs shell / skin (it also renders the NEWS page)
- `index.md` — homepage overview content
- `Origin.md` — source and publishing notes
- `news/` — NEWS posts, one markdown file per post — see `news/README.md`
- additional markdown files — automatically shown in the docs sidebar

## Automatic section sync

The website discovers markdown files from this folder, so adding a new `.md`
file here automatically creates a new section in the sidebar without editing
the HTML skin. On the live Pages deploy this discovery is driven by a
`manifest.json` generated at deploy time (`tools/build-manifest.sh`); the
GitHub contents API is the fallback for other contexts.

## Publishing

GitHub Pages is published from this folder by
`.github/workflows/pages.yml` — every push to `main` that touches `/.docs`
rebuilds and redeploys the site. Repo Settings → Pages → Source must be set
to **GitHub Actions** for this to work (one-time switch).

## News

Drop a dated markdown file into `news/` and push — it appears on the site's
NEWS page automatically with a comment box under it. Full instructions:
`news/README.md` and `/SETUP-PAGES-NEWS.md` at the repo root.
