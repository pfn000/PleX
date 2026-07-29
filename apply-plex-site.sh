#!/usr/bin/env bash
# ══════════════════════════════════════════════════════════════════════════
#  PLEX DOCS SITE — FULL APPLY SCRIPT  (2026-07-29)
#
#  ONE command writes EVERYTHING for the Pages fix + NEWS + comments:
#    - GitHub Actions workflow that deploys /.docs to GitHub Pages
#    - upgraded Docs.PleX.html (NEWS feed, comment boxes, image support,
#      canonical doc ordering, fixed internal links + routing)
#    - NEWS system files + 3 starter posts (incl. the Medium "Future of Ads"
#      article, backdated, with Medium reference links)
#    - terminal tooling (news post helper, manifest builder)
#    - moves the Gemini "AD SPLIT" hero image into .docs/news/ for the
#      ads-article post
#    - stages + commits everything with git
#
#  HOW TO RUN:
#    1. Put this file in the root of your PleX clone (the folder that
#       contains .docs).
#    2. Make sure the Gemini hero png (Gemini_Generated_Image*.png) is in
#       that same folder, or in ~/Downloads / ~/Desktop / ~ — it will be
#       MOVED to .docs/news/ad-split-attention-vs-value.png automatically.
#    3. bash apply-plex-site.sh
#    4. git push
#
#  THEN (one-time, in the browser — see SETUP-PAGES-NEWS.md):
#    - repo Settings → Pages → Source: "GitHub Actions"
#    - Settings → enable Discussions, install giscus app, paste category id
# ══════════════════════════════════════════════════════════════════════════
set -euo pipefail

if [ ! -d .docs ]; then
  echo "ERROR: no .docs folder here — run this from the root of your PleX clone." >&2
  exit 1
fi

mkdir -p .docs/news tools .github/workflows

# ── hero image move ──────────────────────────────────────────────────────
HERO=".docs/news/ad-split-attention-vs-value.png"
if [ ! -f "$HERO" ]; then
  for cand in \
    ./Gemini_Generated_Image_*.png \
    ./ad-split-attention-vs-value.png \
    "$HOME/Downloads"/Gemini_Generated_Image_*.png \
    "$HOME/Desktop"/Gemini_Generated_Image_*.png \
    "$HOME"/Gemini_Generated_Image_*.png
  do
    if [ -f "$cand" ]; then
      echo ">> moving hero image: $cand -> $HERO"
      mv "$cand" "$HERO"
      break
    fi
  done
fi
if [ -f "$HERO" ]; then
  echo "OK: hero banner in place ($HERO)"
else
  echo "!! hero image not found — move the 'AD SPLIT' png to $HERO yourself"
fi

# ── FILE 1/13: .github/workflows/pages.yml ──
cat > ".github/workflows/pages.yml" << 'PLEX_EOF_1'
name: Deploy docs site to GitHub Pages

# WHY THIS WORKFLOW EXISTS:
# The docs live in /.docs — a hidden (dot-prefixed) folder. GitHub's classic
# "deploy from branch" Pages option can only serve / (root) or /docs, never a
# dot-folder, so Pages could never see this content and froze on an old deploy.
# This workflow publishes /.docs directly as the Pages artifact, and generates
# manifest.json so the site can list sections + news without rate-limited API
# calls.
#
# REQUIRED (one time): repo Settings → Pages → "Build and deployment" →
# Source: **GitHub Actions**. Full guide: SETUP-PAGES-NEWS.md

on:
  push:
    branches: ["main"]
    paths:
      - ".docs/**"
      - "tools/build-manifest.sh"
      - ".github/workflows/pages.yml"
  workflow_dispatch: # lets you redeploy from the Actions tab without a commit

permissions:
  contents: read
  pages: write
  id-token: write

concurrency:
  group: "pages"
  cancel-in-progress: true

jobs:
  deploy:
    environment:
      name: github-pages
      url: ${{ steps.deployment.outputs.page_url }}
    runs-on: ubuntu-latest
    steps:
      - name: Checkout
        uses: actions/checkout@v4

      - name: Build site manifest (sections + news index)
        run: bash tools/build-manifest.sh .docs

      - name: Setup Pages
        uses: actions/configure-pages@v5

      - name: Upload /.docs as the Pages artifact
        uses: actions/upload-pages-artifact@v3
        with:
          path: ".docs"

      - name: Deploy to GitHub Pages
        id: deployment
        uses: actions/deploy-pages@v4
PLEX_EOF_1

# ── FILE 2/13: .gitignore ──
cat > ".gitignore" << 'PLEX_EOF_2'
# Generated automatically at deploy time by tools/build-manifest.sh
# (regenerated on every push by .github/workflows/pages.yml — do not commit)
.docs/manifest.json
PLEX_EOF_2

# ── FILE 3/13: tools/build-manifest.sh ──
cat > "tools/build-manifest.sh" << 'PLEX_EOF_3'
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
PLEX_EOF_3

# ── FILE 4/13: tools/news.sh ──
cat > "tools/news.sh" << 'PLEX_EOF_4'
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
PLEX_EOF_4

# ── FILE 5/13: .docs/Docs.PleX.html ──
cat > ".docs/Docs.PleX.html" << 'PLEX_EOF_5'
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8" />
<meta name="viewport" content="width=device-width, initial-scale=1.0" />
<title>"PLEX" — DOCUMENTATION</title>
<meta name="description" content="PleX — a direct-intent programming language built by NCOM Systems. Documentation and news." />
<style>
  :root{
    --black:#0a0a0a;
    --black-2:#121212;
    --black-3:#181818;
    --line:#3a3a3a;
    --line-dim:#262626;
    --white:#f3f1ec;
    --white-dim:#9a978f;
    --caution:#ff5b1f;
    --caution-dim:#8a3315;
    --mono: "JetBrains Mono", "IBM Plex Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace;
    --sans: "Helvetica Neue", Helvetica, Arial, sans-serif;
  }

  *{box-sizing:border-box;}
  html,body{margin:0;padding:0;}
  body{
    background:
      repeating-linear-gradient(135deg, rgba(255,91,31,0.025) 0px, rgba(255,91,31,0.025) 2px, transparent 2px, transparent 14px),
      var(--black);
    color:var(--white);
    font-family:var(--sans);
    min-height:100vh;
  }

  ::selection{ background:var(--caution); color:var(--black); }

  /* ---------- top hazard strip ---------- */
  .hazard{
    height:10px;
    width:100%;
    background:repeating-linear-gradient(135deg, var(--caution) 0px, var(--caution) 16px, var(--black) 16px, var(--black) 32px);
  }

  /* ---------- header ---------- */
  header{
    border-bottom:1px solid var(--line);
    padding:28px clamp(20px, 4vw, 56px) 24px;
    display:flex;
    align-items:flex-end;
    justify-content:space-between;
    flex-wrap:wrap;
    gap:18px;
  }
  .brandblock{ display:flex; flex-direction:column; gap:6px; }
  .brand-quote{
    font-family:var(--mono);
    font-size:11px;
    letter-spacing:0.12em;
    color:var(--caution);
    text-transform:uppercase;
  }
  .brand-title{
    font-family:var(--sans);
    font-weight:800;
    font-size:clamp(28px,5vw,46px);
    letter-spacing:-0.01em;
    line-height:0.95;
    text-transform:uppercase;
    margin:0;
  }
  .brand-title em{
    font-style:normal;
    color:var(--white-dim);
  }
  .brand-sub{
    font-family:var(--mono);
    font-size:12px;
    color:var(--white-dim);
    letter-spacing:0.02em;
  }
  .header-tags{
    display:flex;
    gap:10px;
    flex-wrap:wrap;
    align-items:center;
  }
  .tag{
    font-family:var(--mono);
    font-size:10.5px;
    letter-spacing:0.08em;
    text-transform:uppercase;
    border:1px solid var(--line);
    padding:6px 10px;
    color:var(--white-dim);
  }
  .tag.live{
    border-color:var(--caution);
    color:var(--caution);
  }
  .tag.live::before{
    content:"";
    display:inline-block;
    width:6px; height:6px;
    border-radius:50%;
    background:var(--caution);
    margin-right:7px;
    box-shadow:0 0 6px var(--caution);
  }

  /* ---------- layout ---------- */
  .shell{
    display:grid;
    grid-template-columns: 270px 1fr;
    max-width:1320px;
    margin:0 auto;
  }
  @media (max-width: 860px){
    .shell{ grid-template-columns: 1fr; }
  }

  /* ---------- sidebar ---------- */
  nav.sidebar{
    border-right:1px solid var(--line);
    padding:30px 20px 60px;
    position:sticky;
    top:0;
    align-self:start;
    height:100vh;
    overflow-y:auto;
  }
  @media (max-width: 860px){
    nav.sidebar{ position:static; height:auto; border-right:none; border-bottom:1px solid var(--line); }
  }
  .sidebar-label{
    font-family:var(--mono);
    font-size:10px;
    letter-spacing:0.16em;
    text-transform:uppercase;
    color:var(--caution);
    margin:0 0 14px;
  }
  .sidebar-label::before{ content:'"'; }
  .sidebar-label::after{ content:'"'; }

  .navlist{ list-style:none; margin:0 0 30px; padding:0; }
  .navlist li{ margin:0; }
  .navlink{
    display:block;
    font-family:var(--mono);
    font-size:13px;
    color:var(--white-dim);
    text-decoration:none;
    padding:9px 0 9px 16px;
    border-left:2px solid var(--line-dim);
    transition:color .12s, border-color .12s, padding-left .12s;
    cursor:pointer;
  }
  .navlink:hover{
    color:var(--white);
    border-left-color:var(--white-dim);
    padding-left:20px;
  }
  .navlink.active{
    color:var(--white);
    border-left-color:var(--caution);
    font-weight:600;
  }
  .navlink .nd{
    display:block;
    font-size:10px;
    letter-spacing:0.08em;
    text-transform:uppercase;
    color:var(--caution-dim);
    margin-top:2px;
  }
  .navlink:hover .nd{ color:var(--caution); }

  .sidebar-foot{
    font-family:var(--mono);
    font-size:10.5px;
    color:var(--white-dim);
    line-height:1.7;
    border-top:1px solid var(--line-dim);
    padding-top:16px;
    margin-top:10px;
  }
  .sidebar-foot a{ color:var(--caution); }

  /* ---------- main content ---------- */
  main{
    padding:clamp(28px,4vw,60px) clamp(20px,5vw,72px) 120px;
    min-width:0;
  }

  #search{
    width:100%;
    background:var(--black-2);
    border:1px solid var(--line);
    color:var(--white);
    font-family:var(--mono);
    font-size:13px;
    padding:11px 14px;
    margin-bottom:26px;
    letter-spacing:0.02em;
  }
  #search::placeholder{ color:var(--white-dim); }
  #search:focus{ outline:none; border-color:var(--caution); }

  .content{
    max-width:760px;
  }
  .content h1{
    font-size:clamp(26px,4vw,38px);
    text-transform:uppercase;
    letter-spacing:-0.01em;
    font-weight:800;
    border-bottom:3px solid var(--caution);
    padding-bottom:14px;
    margin:0 0 26px;
  }
  .content h2{
    font-size:20px;
    text-transform:uppercase;
    letter-spacing:0.01em;
    font-weight:700;
    margin:42px 0 14px;
    padding-left:14px;
    border-left:3px solid var(--caution);
  }
  .content h3{
    font-family:var(--mono);
    font-size:14px;
    text-transform:uppercase;
    letter-spacing:0.08em;
    color:var(--caution-dim);
    margin:28px 0 10px;
  }
  .content p{
    line-height:1.7;
    color:#d8d6cf;
    margin:0 0 16px;
    font-size:15.5px;
  }
  .content a{ color:var(--caution); text-decoration:underline; text-decoration-color:var(--caution-dim); text-underline-offset:3px; }
  .content a:hover{ text-decoration-color:var(--caution); }
  .content ul, .content ol{
    color:#d8d6cf;
    line-height:1.8;
    padding-left:22px;
    margin:0 0 18px;
    font-size:15.5px;
  }
  .content li{ margin-bottom:4px; }
  .content code{
    font-family:var(--mono);
    background:var(--black-3);
    border:1px solid var(--line-dim);
    padding:1px 6px;
    font-size:0.88em;
    color:var(--white);
  }
  .content pre{
    background:var(--black-2);
    border:1px solid var(--line);
    border-left:3px solid var(--caution);
    padding:18px 20px;
    overflow-x:auto;
    margin:0 0 22px;
  }
  .content pre code{
    background:none;
    border:none;
    padding:0;
    font-size:13px;
    line-height:1.65;
    color:var(--white);
  }
  .content blockquote{
    margin:0 0 20px;
    padding:4px 0 4px 18px;
    border-left:2px solid var(--white-dim);
    color:var(--white-dim);
    font-style:normal;
  }
  .content hr{
    border:none;
    border-top:1px solid var(--line-dim);
    margin:36px 0;
  }
  .content table{
    width:100%;
    border-collapse:collapse;
    margin:0 0 24px;
    font-size:14px;
  }
  .content th, .content td{
    border:1px solid var(--line);
    padding:9px 12px;
    text-align:left;
  }
  .content th{
    font-family:var(--mono);
    text-transform:uppercase;
    font-size:11px;
    letter-spacing:0.05em;
    color:var(--caution);
    background:var(--black-2);
  }
  .content td{ color:#d8d6cf; }
  .content strong{ color:var(--white); }
  .content img{
    max-width:100%;
    height:auto;
    display:block;
    margin:6px 0 22px;
    border:1px solid var(--line);
  }
  .newscard .cardimg{
    width:100%;
    max-height:220px;
    object-fit:cover;
    display:block;
    margin:-4px 0 14px;
    border:1px solid var(--line);
  }

  .label-strip{
    font-family:var(--mono);
    font-size:10.5px;
    letter-spacing:0.1em;
    text-transform:uppercase;
    color:var(--black);
    background:var(--caution);
    display:inline-block;
    padding:4px 10px;
    margin-bottom:18px;
  }

  .state{
    font-family:var(--mono);
    color:var(--white-dim);
    font-size:13px;
    padding:40px 0;
    line-height:1.8;
  }
  .state.err{ color:var(--caution); }

  /* ---------- news ---------- */
  .newscard{
    display:block;
    border:1px solid var(--line);
    border-left:3px solid var(--caution);
    background:var(--black-2);
    padding:18px 20px;
    margin:0 0 18px;
    text-decoration:none;
    transition:border-color .12s;
  }
  .newscard:hover{ border-color:var(--white-dim); }
  .newscard h2{
    margin:8px 0 10px;
    padding:0;
    border:none;
    font-size:19px;
  }
  .newscard p{
    margin:0;
    color:var(--white-dim);
    font-size:14px;
    line-height:1.6;
  }
  .newscard .more{
    display:inline-block;
    margin-top:12px;
    font-family:var(--mono);
    font-size:11px;
    letter-spacing:0.1em;
    text-transform:uppercase;
    color:var(--caution);
  }
  .newsdate{
    font-family:var(--mono);
    font-size:10.5px;
    letter-spacing:0.1em;
    text-transform:uppercase;
    color:var(--caution);
  }
  .postbar{
    display:flex;
    justify-content:space-between;
    align-items:center;
    gap:12px;
    flex-wrap:wrap;
    margin-bottom:26px;
  }
  .postbar a{
    font-family:var(--mono);
    font-size:11.5px;
    letter-spacing:0.08em;
    text-transform:uppercase;
    color:var(--white-dim);
    text-decoration:none;
  }
  .postbar a:hover{ color:var(--caution); }

  /* ---------- comments ---------- */
  #comments{
    margin-top:44px;
    border-top:1px solid var(--line-dim);
    padding-top:8px;
  }
  #comments h2{ border:none; padding-left:0; }
  #comments .note{
    color:var(--white-dim);
    font-size:13.5px;
    font-family:var(--mono);
    margin-bottom:22px;
  }
  #giscus-box{ min-height:120px; }

  footer{
    border-top:1px solid var(--line);
    padding:30px clamp(20px,5vw,72px);
    font-family:var(--mono);
    font-size:11px;
    color:var(--white-dim);
    letter-spacing:0.04em;
    display:flex;
    justify-content:space-between;
    flex-wrap:wrap;
    gap:10px;
  }
  footer a{ color:var(--caution); text-decoration:none; }

  /* scrollbar, webkit only, cosmetic */
  ::-webkit-scrollbar{ width:10px; height:10px; }
  ::-webkit-scrollbar-track{ background:var(--black); }
  ::-webkit-scrollbar-thumb{ background:var(--line); }
  ::-webkit-scrollbar-thumb:hover{ background:var(--white-dim); }
</style>
</head>
<body>

<div class="hazard"></div>

<header>
  <div class="brandblock">
    <div class="brand-quote">"not a derivative work"</div>
    <h1 class="brand-title">PLEX <em>// DOCS</em></h1>
    <div class="brand-sub">NCOM Systems &mdash; direct intent commands, signed at the hardware lane</div>
  </div>
  <div class="header-tags">
    <span class="tag live">live from main</span>
    <span class="tag">v0.1.0</span>
    <span class="tag">proprietary</span>
  </div>
</header>

<div class="shell">
  <nav class="sidebar">
    <p class="sidebar-label">sections</p>
    <ul class="navlist" id="navlist">
      <li class="state">loading index&hellip;</li>
    </ul>

    <p class="sidebar-label">news</p>
    <ul class="navlist" id="newslist">
      <li class="state">loading news&hellip;</li>
    </ul>

    <p class="sidebar-label">contact</p>
    <ul class="navlist">
      <li><a class="navlink" href="https://github.com/pfn000/PleX/discussions" target="_blank" rel="noopener">message me &#x2197;</a></li>
      <li><a class="navlink" href="mailto:SaidieQN@ncomsystems.co">email &#x2197;</a></li>
    </ul>

    <p class="sidebar-label">repo</p>
    <ul class="navlist">
      <li><a class="navlink" href="https://github.com/pfn000/PleX" target="_blank" rel="noopener">source &#x2197;</a></li>
      <li><a class="navlink" href="https://github.com/pfn000/PleX/issues" target="_blank" rel="noopener">issues &#x2197;</a></li>
      <li><a class="navlink" href="https://github.com/pfn000/PleX/discussions" target="_blank" rel="noopener">discussions &#x2197;</a></li>
      <li><a class="navlink" href="https://liberapay.com/SaidieQN" target="_blank" rel="noopener">support this &#x2197;</a></li>
    </ul>

    <div class="sidebar-foot">
      Maintained solo by <a href="https://github.com/pfn000" target="_blank" rel="noopener">@pfn000</a>.<br/>
      News posts come only from this repo &mdash; if it's here, it's official.<br/><br/>
      This repo went through a corruption incident in 2026. If a page 404s, it's mid-rebuild &mdash; see "Origin."
    </div>
  </nav>

  <main>
    <input type="text" id="search" placeholder='search sections &amp; news&hellip;  "' aria-label="Search documentation sections and news" />
    <div class="content" id="content">
      <div class="state">fetching documentation from github&hellip;</div>
    </div>
  </main>
</div>

<footer>
  <span>"PLEX" &mdash; NCOM SYSTEMS</span>
  <span><a href="#news">NEWS</a> &middot; <a href="https://github.com/pfn000/PleX" target="_blank" rel="noopener">GITHUB &#x2197;</a></span>
</footer>

<script>
(function(){
  "use strict";

  const REPO = "pfn000/PleX";
  const BRANCH = "main";
  const DOCS_PATH = ".docs";
  const API_BASE = `https://api.github.com/repos/${REPO}/contents/${DOCS_PATH}?ref=${BRANCH}`;
  const NEWS_API_BASE = `https://api.github.com/repos/${REPO}/contents/${DOCS_PATH}/news?ref=${BRANCH}`;
  const RAW_BASE = `https://raw.githubusercontent.com/${REPO}/${BRANCH}/${DOCS_PATH}`;
  const DISCUSSIONS_URL = `https://github.com/${REPO}/discussions`;

  // ════════════════════════════════════════════════════════════════════
  //  ONE-TIME COMMENTS SETUP (2 minutes):
  //  Everything is pre-filled EXCEPT categoryId. Get it free at
  //  https://giscus.app after (1) enabling Discussions on the repo and
  //  (2) installing the giscus app. Full steps: SETUP-PAGES-NEWS.md.
  // ════════════════════════════════════════════════════════════════════
  const GISCUS = {
    repo: "pfn000/PleX",
    repoId: "R_kgDORbVoNg",
    category: "Announcements",
    categoryId: "PASTE_CATEGORY_ID_HERE",   // <-- paste from giscus.app, then push
    theme: "transparent_dark"
  };

  // Files we never want surfaced as their own sidebar entries.
  const EXCLUDE = new Set(["docs.plex.html", "index.html"]);
  // Order priority — lower sorts first. Anything unlisted falls back to alphabetical.
  // Ordered to match the current, canonical doc set (per @pfn000, 2026-07-29).
  const PRIORITY = {
    "index.md": 0,
    "getting-started.md": 1,
    "overview.md": 2,
    "why-plex.md": 3,
    "plexcode-spec.md": 4,
    "mf-format.md": 5,
    "player-spec.md": 6,
    "bridge-architecture.md": 7,
    "build-plan.md": 8,
    "origin.md": 9
  };
  // Fallback list used only if both the deployed manifest and the GitHub
  // contents API are unreachable (anonymous API shares 60/hr per IP).
  // Keep this in sync with what actually lives in /.docs.
  const FALLBACK_FILES = ["index.md", "getting-started.md", "Overview.md", "Origin.md", "README.md"];
  // Same idea for news — used only if manifest + API both fail.
  const FALLBACK_NEWS = [
    "2026-07-29-news-and-comments-are-live.md",
    "2026-07-16-nude-sdk-joins-plex.md",
    "2026-07-08-the-future-of-ads-shouldnt-interrupt-us.md"
  ];
  // Sidebar shows at most this many news entries.
  const NEWS_SIDEBAR_COUNT = 8;

  const navlistEl = document.getElementById("navlist");
  const newslistEl = document.getElementById("newslist");
  const contentEl = document.getElementById("content");
  const searchEl = document.getElementById("search");

  let sections = [];  // { name, label, path, slug }
  let newsFiles = []; // raw filenames in .docs/news, newest first
  const newsContentCache = new Map(); // filename -> markdown text

  function labelFromFilename(filename){
    if(filename.toLowerCase() === "index.md") return "Home";
    return filename
      .replace(/\.md$/i, "")
      .replace(/[-_]+/g, " ")
      .replace(/\b\w/g, c => c.toUpperCase());
  }

  function humanize(s){
    return s.replace(/[-_]+/g, " ").replace(/\b\w/g, c => c.toUpperCase());
  }

  function escapeHtml(s){
    return s.replace(/[&<>"']/g, c => ({
      "&":"&amp;","<":"&lt;",">":"&gt;","\"":"&quot;","'":"&#39;"
    }[c]));
  }

  // ---------- news helpers ----------

  // Post filenames look like: 2026-07-29-some-slug.md
  // The date prefix drives ordering; the rest becomes the default title.
  function newsMeta(name){
    const base = name.replace(/\.md$/i, "");
    const m = name.match(/^(\d{4})-(\d{2})-(\d{2})-(.+)\.md$/i);
    if(m){
      const d = new Date(`${m[1]}-${m[2]}-${m[3]}T00:00:00`);
      const dateStr = isNaN(d) ? "" : d.toLocaleDateString("en-US", { year:"numeric", month:"long", day:"numeric" });
      return { name, base, dateStr, slugTitle: humanize(m[4]) };
    }
    return { name, base, dateStr: "", slugTitle: humanize(base) };
  }

  function extractTitle(md, fallback){
    const t = md.match(/^#\s+(.+)$/m);
    return t ? t[1].replace(/[*_`]/g, "").trim() : fallback;
  }

  function extractExcerpt(md, maxLen){
    maxLen = maxLen || 220;
    const line = md.split("\n")
      .map(l => l.trim())
      .filter(l => l
        && !/^#{1,6}\s/.test(l)
        && !/^```/.test(l)
        && !/^>\s?/.test(l)
        && !/^\|/.test(l)
        && !/^!\[/.test(l)
        && !/^[-*]\s/.test(l)
        && !/^\d+\.\s/.test(l)
        && !/^---+$/.test(l)
      )[0] || "";
    const plain = line
      .replace(/\[([^\]]+)\]\(([^)]+)\)/g, "$1")
      .replace(/[*_`]/g, "");
    return plain.length > maxLen ? plain.slice(0, maxLen - 1).trimEnd() + "…" : plain;
  }

  // First image in a post, if any — used as the card thumbnail.
  function extractFirstImage(md){
    const m = md.match(/!\[[^\]]*\]\(([^)\s]+)[^)]*\)/);
    return m ? m[1] : null;
  }

  function resolveAsset(src, basePath){
    if(/^https?:\/\//.test(src) || src.charAt(0) === "/") return src;
    return (basePath || "") + src.replace(/^\.\//, "");
  }

  async function fetchNewsMd(name){
    if(newsContentCache.has(name)) return newsContentCache.get(name);
    const res = await fetch(`${RAW_BASE}/news/${encodeURIComponent(name)}`, { cache: "no-store" });
    if(!res.ok) throw new Error(`HTTP ${res.status}`);
    const md = await res.text();
    newsContentCache.set(name, md);
    return md;
  }

  // Minimal, dependency-free markdown renderer.
  // Covers: headings, bold/italic, inline code, fenced code blocks,
  // images, links, lists, blockquotes, hr, tables, paragraphs.
  // basePath prefixes relative image srcs (news posts pass "news/").
  function renderMarkdown(md, basePath){
    const lines = md.replace(/\r\n/g, "\n").split("\n");
    let html = "";
    let i = 0;
    let inCode = false, codeBuf = [], codeLang = "";
    let listBuf = [], listType = null;

    function flushList(){
      if(listBuf.length){
        const tag = listType === "ol" ? "ol" : "ul";
        html += `<${tag}>${listBuf.join("")}</${tag}>`;
        listBuf = []; listType = null;
      }
    }

    function inline(text){
      text = escapeHtml(text);
      text = text.replace(/!\[([^\]]*)\]\(([^)\s]+)(?:\s+"([^"]*)")?\)/g, (m, alt, src) =>
        `<img src="${resolveAsset(src, basePath)}" alt="${alt}" loading="lazy"/>`
      );
      text = text.replace(/`([^`]+)`/g, (m,c) => `<code>${c}</code>`);
      text = text.replace(/\*\*([^*]+)\*\*/g, "<strong>$1</strong>");
      text = text.replace(/(?<!\*)\*([^*]+)\*(?!\*)/g, "<em>$1</em>");
      text = text.replace(/\[([^\]]+)\]\(([^)]+)\)/g, (m, t, href) => {
        let resolvedHref = href;
        if(/^#/.test(href)){
          resolvedHref = href; // in-site route (e.g. #news) — leave alone
        }
        else if(!/^https?:\/\//.test(href) && href.endsWith(".md")){
          resolvedHref = "#" + href.replace(/^\.?\//, "").replace(/\.md$/i, "");
        }
        const external = /^https?:\/\//.test(href);
        return `<a href="${resolvedHref}"${external ? ' target="_blank" rel="noopener"' : ' class="internal-link"'}>${t}</a>`;
      });
      return text;
    }

    while(i < lines.length){
      const line = lines[i];

      // fenced code
      const fence = line.match(/^```(\w*)\s*$/);
      if(fence){
        if(!inCode){ inCode = true; codeLang = fence[1] || ""; codeBuf = []; }
        else {
          html += `<pre><code class="lang-${codeLang}">${escapeHtml(codeBuf.join("\n"))}</code></pre>`;
          inCode = false;
        }
        i++; continue;
      }
      if(inCode){ codeBuf.push(line); i++; continue; }

      // table (simple GFM)
      if(/^\|.*\|\s*$/.test(line) && lines[i+1] && /^\|?\s*:?-+:?\s*(\|\s*:?-+:?\s*)*\|?\s*$/.test(lines[i+1])){
        const headCells = line.split("|").slice(1,-1).map(c=>c.trim());
        let tableHtml = "<table><thead><tr>" + headCells.map(c=>`<th>${inline(c)}</th>`).join("") + "</tr></thead><tbody>";
        i += 2;
        while(i < lines.length && /^\|.*\|\s*$/.test(lines[i])){
          const cells = lines[i].split("|").slice(1,-1).map(c=>c.trim());
          tableHtml += "<tr>" + cells.map(c=>`<td>${inline(c)}</td>`).join("") + "</tr>";
          i++;
        }
        tableHtml += "</tbody></table>";
        html += tableHtml;
        continue;
      }

      // heading
      const h = line.match(/^(#{1,6})\s+(.*)$/);
      if(h){
        flushList();
        const level = h[1].length;
        const id = h[2].toLowerCase().replace(/[^a-z0-9]+/g,"-").replace(/(^-|-$)/g,"");
        html += `<h${level} id="${id}">${inline(h[2])}</h${level}>`;
        i++; continue;
      }

      // hr
      if(/^---+\s*$/.test(line)){
        flushList();
        html += "<hr/>";
        i++; continue;
      }

      // blockquote
      if(/^>\s?/.test(line)){
        flushList();
        let buf = [];
        while(i < lines.length && /^>\s?/.test(lines[i])){
          buf.push(lines[i].replace(/^>\s?/, ""));
          i++;
        }
        html += `<blockquote><p>${inline(buf.join(" "))}</p></blockquote>`;
        continue;
      }

      // unordered list
      const ul = line.match(/^[-*]\s+(.*)$/);
      if(ul){
        if(listType !== "ul"){ flushList(); listType = "ul"; }
        listBuf.push(`<li>${inline(ul[1])}</li>`);
        i++; continue;
      }

      // ordered list
      const ol = line.match(/^\d+\.\s+(.*)$/);
      if(ol){
        if(listType !== "ol"){ flushList(); listType = "ol"; }
        listBuf.push(`<li>${inline(ol[1])}</li>`);
        i++; continue;
      }

      // blank line
      if(/^\s*$/.test(line)){
        flushList();
        i++; continue;
      }

      // paragraph (collect until blank/structural line)
      flushList();
      let buf = [line];
      i++;
      while(i < lines.length && !/^\s*$/.test(lines[i]) && !/^#{1,6}\s/.test(lines[i]) && !/^[-*]\s/.test(lines[i]) && !/^\d+\.\s/.test(lines[i]) && !/^```/.test(lines[i]) && !/^>\s?/.test(lines[i])){
        buf.push(lines[i]); i++;
      }
      html += `<p>${inline(buf.join(" "))}</p>`;
    }
    flushList();
    return html;
  }

  // ---------- active-state management ----------

  function setActiveSection(slug){
    document.querySelectorAll("#navlist .navlink[data-slug]").forEach(a => {
      a.classList.toggle("active", a.dataset.slug === slug);
    });
    document.querySelectorAll("#newslist .navlink").forEach(a => a.classList.remove("active"));
  }

  function setActiveNews(base){
    document.querySelectorAll("#newslist .navlink[data-newsslug]").forEach(a => {
      a.classList.toggle("active", a.dataset.newsslug === base);
    });
    document.querySelectorAll("#navlist .navlink").forEach(a => a.classList.remove("active"));
  }

  // ---------- docs sections ----------

  async function loadSection(path, slug){
    contentEl.innerHTML = `<div class="state">loading "${escapeHtml(slug)}"&hellip;</div>`;
    try{
      const res = await fetch(`${RAW_BASE}/${encodeURIComponent(path)}`, { cache: "no-store" });
      if(!res.ok) throw new Error(`HTTP ${res.status}`);
      const md = await res.text();
      contentEl.innerHTML = `<div class="label-strip">${escapeHtml(slug)}</div>` + renderMarkdown(md);
      setActiveSection(slug);
      document.title = '"PLEX" — DOCUMENTATION';
      window.scrollTo({top:0, behavior:"instant"});

      // intercept internal links (both "#slug" section links and in-site routes like "#news")
      contentEl.querySelectorAll("a.internal-link").forEach(a => {
        a.addEventListener("click", (e) => {
          e.preventDefault();
          location.hash = a.getAttribute("href"); // route() handles the rest
        });
      });
    }catch(err){
      contentEl.innerHTML = `<div class="state err">could not load "${escapeHtml(slug)}" &mdash; ${escapeHtml(err.message)}.<br/><br/>this file may have moved or been removed during repo recovery. check <a href="#origin">"origin"</a> for current status, or view it directly on <a href="https://github.com/${REPO}/blob/${BRANCH}/${DOCS_PATH}/${encodeURIComponent(path)}" target="_blank" rel="noopener">github</a>.</div>`;
    }
  }

  function navigateBySlug(slug){
    const match = sections.find(s => s.slug === slug);
    if(match){ loadSection(match.path, match.slug); }
    else {
      contentEl.innerHTML = `<div class="state err">no section named "${escapeHtml(slug)}" was found in this index.</div>`;
    }
  }

  function buildNav(){
    navlistEl.innerHTML = "";
    sections.forEach(s => {
      const li = document.createElement("li");
      const a = document.createElement("a");
      a.className = "navlink";
      a.dataset.slug = s.slug;
      a.textContent = s.label;
      a.href = "#" + s.slug;
      li.appendChild(a);
      navlistEl.appendChild(li);
    });
  }

  // ---------- news views ----------

  function buildNewsNav(){
    newslistEl.innerHTML = "";
    if(newsFiles.length === 0){
      newslistEl.innerHTML = `<li class="state" style="padding:6px 0">no posts yet</li>`;
      return;
    }
    newsFiles.slice(0, NEWS_SIDEBAR_COUNT).forEach(name => {
      const meta = newsMeta(name);
      const li = document.createElement("li");
      const a = document.createElement("a");
      a.className = "navlink";
      a.dataset.newsslug = meta.base;
      a.href = "#news/" + meta.base;
      a.innerHTML = `${escapeHtml(meta.slugTitle)}${meta.dateStr ? `<span class="nd">${escapeHtml(meta.dateStr)}</span>` : ""}`;
      li.appendChild(a);
      newslistEl.appendChild(li);
    });
    const li = document.createElement("li");
    const a = document.createElement("a");
    a.className = "navlink";
    a.href = "#news";
    a.style.color = "var(--caution)";
    a.textContent = "all news \u2193";
    li.appendChild(a);
    newslistEl.appendChild(li);
  }

  async function renderNewsIndex(){
    setActiveNews(null);
    contentEl.innerHTML = `<div class="state">loading news&hellip;</div>`;

    const items = await Promise.all(newsFiles.map(async name => {
      const meta = newsMeta(name);
      try{
        const md = await fetchNewsMd(name);
        return Object.assign({}, meta, {
          title: extractTitle(md, meta.slugTitle),
          excerpt: extractExcerpt(md),
          img: extractFirstImage(md)
        });
      }catch(err){
        return Object.assign({}, meta, { title: meta.slugTitle, excerpt: "(preview unavailable)", img: null });
      }
    }));

    let html = `<div class="label-strip">news</div>
      <h1>News &amp; Updates</h1>
      <p>Official announcements from <strong>NCOM Systems</strong> — posted straight from the terminal, one markdown file at a time. Only <a href="https://github.com/pfn000" target="_blank" rel="noopener">@pfn000</a> can publish here, but <strong>comments are open to everyone</strong> under each post (GitHub sign-in).</p>
      <hr/>`;

    if(items.length === 0){
      html += `<div class="state">no posts yet — check back soon.</div>`;
    }else{
      items.forEach(it => {
        html += `
        <a class="newscard" href="#news/${encodeURIComponent(it.base)}">
          ${it.img ? `<img class="cardimg" src="${resolveAsset(it.img, "news/")}" alt="" loading="lazy"/>` : ""}
          <span class="newsdate">${escapeHtml(it.dateStr || "undated")}</span>
          <h2>${escapeHtml(it.title)}</h2>
          <p>${escapeHtml(it.excerpt)}</p>
          <span class="more">read &amp; comment &#x2192;</span>
        </a>`;
      });
    }
    contentEl.innerHTML = html;
    document.title = '"PLEX" — NEWS';
    window.scrollTo({top:0, behavior:"instant"});
  }

  async function renderNewsPost(base){
    base = decodeURIComponent(base);
    const meta = newsMeta(base + ".md");
    contentEl.innerHTML = `<div class="state">loading "${escapeHtml(base)}"&hellip;</div>`;
    try{
      const md = await fetchNewsMd(meta.name);
      contentEl.innerHTML = `
        <div class="postbar">
          <a href="#news">&#x2190; all news</a>
          <a href="${DISCUSSIONS_URL}" target="_blank" rel="noopener">message @pfn000 &#x2197;</a>
        </div>
        <div class="label-strip">${escapeHtml(meta.dateStr || "news")}</div>
        ${renderMarkdown(md, "news/")}
        <div id="comments">
          <h2>Comments</h2>
          <p class="note">sign in with github to comment — threads live in this repo's <a href="${DISCUSSIONS_URL}" target="_blank" rel="noopener">discussions &#x2197;</a></p>
          <div id="giscus-box"></div>
        </div>`;
      setActiveNews(base);
      document.title = `"PLEX" — ${extractTitle(md, meta.slugTitle).toUpperCase()}`;
      window.scrollTo({top:0, behavior:"instant"});

      // in-post markdown links
      contentEl.querySelectorAll("a.internal-link").forEach(a => {
        a.addEventListener("click", (e) => {
          e.preventDefault();
          location.hash = a.getAttribute("href");
        });
      });

      mountComments("news/" + base);
    }catch(err){
      contentEl.innerHTML = `<div class="state err">could not load post "${escapeHtml(base)}" &mdash; ${escapeHtml(err.message)}.<br/><br/><a href="#news">&#x2190; back to all news</a></div>`;
    }
  }

  // ---------- comments (giscus, backed by GitHub Discussions) ----------

  function mountComments(term){
    const box = document.getElementById("giscus-box");
    if(!box) return;

    if(GISCUS.categoryId.indexOf("PASTE_") === 0){
      box.innerHTML = `<div class="state">comments aren't wired up yet — the site owner has one 2-minute setup step left.<br/><br/>meanwhile: <a href="${DISCUSSIONS_URL}" target="_blank" rel="noopener">start or read this thread on github discussions &#x2197;</a></div>`;
      return;
    }

    // Inject a fresh giscus client configured for THIS post's thread.
    const s = document.createElement("script");
    s.src = "https://giscus.app/client.js";
    s.async = true;
    s.crossOrigin = "anonymous";
    const attrs = {
      "data-repo": GISCUS.repo,
      "data-repo-id": GISCUS.repoId,
      "data-category": GISCUS.category,
      "data-category-id": GISCUS.categoryId,
      "data-mapping": "specific",
      "data-term": term,
      "data-strict": "0",
      "data-reactions-enabled": "1",
      "data-emit-metadata": "0",
      "data-input-position": "top",
      "data-theme": GISCUS.theme,
      "data-lang": "en",
      "data-loading": "lazy"
    };
    for(const k in attrs) s.setAttribute(k, attrs[k]);
    box.appendChild(s);
  }

  // ---------- routing ----------
  //  #home-ish slugs  -> docs sections
  //  #news            -> news index
  //  #news/<base>     -> single post + comments

  function route(hash){
    const h = (hash || "").replace(/^#\/?/, "");
    if(!h){
      if(sections[0]) loadSection(sections[0].path, sections[0].slug);
      return;
    }
    if(h === "news"){ renderNewsIndex(); return; }
    if(h.indexOf("news/") === 0){ renderNewsPost(h.slice(5)); return; }
    navigateBySlug(h);
  }

  window.addEventListener("hashchange", () => route(location.hash));

  // ---------- search (sections + news sidebar) ----------

  searchEl.addEventListener("input", () => {
    const q = searchEl.value.trim().toLowerCase();
    document.querySelectorAll("#navlist li, #newslist li").forEach(li => {
      li.style.display = (!q || li.textContent.toLowerCase().includes(q)) ? "" : "none";
    });
  });

  // ---------- discovery: manifest first, API second, hardcoded last ----------

  async function fetchManifest(){
    // The Pages workflow generates manifest.json at deploy time, so the
    // live site never depends on rate-limited API calls.
    try{
      const res = await fetch("manifest.json", { cache: "no-store" });
      if(!res.ok) throw new Error(`HTTP ${res.status}`);
      const j = await res.json();
      if(j && Array.isArray(j.sections) && Array.isArray(j.news)) return j;
    }catch(err){
      console.info("no deployed manifest.json, falling back to GitHub API:", err.message);
    }
    return null;
  }

  async function init(){
    const manifest = await fetchManifest();

    // --- docs sections ---
    let sectionNames = null;
    if(manifest && manifest.sections.length){
      sectionNames = manifest.sections.filter(n => !EXCLUDE.has(n.toLowerCase()));
    }
    if(!sectionNames){
      try{
        const res = await fetch(API_BASE, { headers: { "Accept": "application/vnd.github+json" } });
        if(!res.ok) throw new Error(`GitHub API responded ${res.status}`);
        const files = await res.json();
        sectionNames = files
          .filter(f => f.type === "file" && /\.md$/i.test(f.name) && !EXCLUDE.has(f.name.toLowerCase()))
          .map(f => f.name);
      }catch(err){
        console.warn("docs index API failed, using fallback file list:", err.message);
        sectionNames = FALLBACK_FILES;
      }
    }
    sections = buildSections(sectionNames);

    if(sections.length === 0){
      navlistEl.innerHTML = `<li class="state err">no markdown files found in /${DOCS_PATH}</li>`;
    }else{
      buildNav();
    }

    // --- news ---
    if(manifest){
      newsFiles = manifest.news;
    }else{
      try{
        const res = await fetch(NEWS_API_BASE, { headers: { "Accept": "application/vnd.github+json" } });
        if(!res.ok) throw new Error(`GitHub API responded ${res.status}`);
        const files = await res.json();
        newsFiles = files
          .filter(f => f.type === "file" && /\.md$/i.test(f.name) && !/^(readme|index)\.md$/i.test(f.name))
          .map(f => f.name)
          .sort()
          .reverse();
      }catch(err){
        console.warn("news index API failed, using fallback list:", err.message);
        newsFiles = FALLBACK_NEWS;
      }
    }
    buildNewsNav();

    route(location.hash);
  }

  function buildSections(filenames){
    return filenames
      .filter(name => /\.md$/i.test(name))
      .map(name => ({
        name,
        label: labelFromFilename(name),
        path: name,
        slug: name.replace(/\.md$/i, "").toLowerCase()
      }))
      .sort((a,b) => {
        const pa = PRIORITY[a.name.toLowerCase()] ?? 99;
        const pb = PRIORITY[b.name.toLowerCase()] ?? 99;
        if(pa !== pb) return pa - pb;
        return a.label.localeCompare(b.label);
      });
  }

  init();
})();
</script>

</body>
</html>
PLEX_EOF_5

# ── FILE 6/13: .docs/README.md ──
cat > ".docs/README.md" << 'PLEX_EOF_6'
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
PLEX_EOF_6

# ── FILE 7/13: .docs/Overview.md ──
cat > ".docs/Overview.md" << 'PLEX_EOF_7'
# Overview

PlexCode documentation now uses the root `/.docs` folder as the official website source.

## What this site does

- uses `Docs.PleX.html` as the visual shell
- auto-discovers markdown files in `/.docs`
- loads each markdown file as a website section without leaving the site
- publishes the root `/.docs` folder through GitHub Pages using a custom workflow

## Core sections

- [Origin](./Origin.md)
- [Getting Started](./getting-started.md)
- [Why PleX](./Why-PleX.md)
- [PlexCode Spec](./PLEXCODE-SPEC.md)
- [MF Format](./MF-FORMAT.md)
- [Player Spec](./PLAYER-SPEC.md)
- [Bridge Architecture](./BRIDGE-ARCHITECTURE.md)
- [Build Plan](./BUILD-PLAN.md)
- [Nude](./Nude.md)
- [News & Updates](#news)
PLEX_EOF_7

# ── FILE 8/13: .docs/index.md ──
cat > ".docs/index.md" << 'PLEX_EOF_8'
# PleX Official Documentation

Welcome to the official documentation site for **PleX**.

## Quick Links

- [Getting Started](./getting-started.md)
- [News & Updates](#news)
- [Security](https://github.com/pfn000/PleX/blob/main/.github/SECURITY.md)
- [Code of Conduct](https://github.com/pfn000/PleX/blob/main/.github/CODE_OF_CONDUCT.md)
- [Legal](https://github.com/pfn000/PleX/blob/main/.github/LEGAL.md)

PLEX_EOF_8

# ── FILE 9/13: .docs/news/README.md ──
cat > ".docs/news/README.md" << 'PLEX_EOF_9'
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
PLEX_EOF_9

# ── FILE 10/13: .docs/news/2026-07-29-news-and-comments-are-live.md ──
cat > ".docs/news/2026-07-29-news-and-comments-are-live.md" << 'PLEX_EOF_10'
# The PleX NEWS page is live — with comments

The docs site finally has a proper home for announcements: this NEWS page. Every update, release note, migration notice, and random progress drop from NCOM Systems will land here from now on — posted straight from the terminal, one markdown file at a time.

## How it works

- **Only I can post.** Posts are files committed to this repository, and only people with push access can publish — which is just me. If you see it here, it's official.
- **Everyone can talk back.** Each post has a comment box underneath it. Sign in with your GitHub account and say whatever — questions, ideas, complaints. Reactions work too.
- **You can also message me directly.** The sidebar has **"message me"** (GitHub Discussions) and an **email** link. Discussions is best — I read everything there.

Comments live in the repo's Discussions tab, so nothing gets lost and everything is searchable later.

## What's next

The docs rebuild is continuing — the PlexCode spec pages, the `.mf` format doc, and the player spec are all readable from the sidebar already. More news soon.

— pfn000 / NCOM Systems
PLEX_EOF_10

# ── FILE 11/13: .docs/news/2026-07-16-nude-sdk-joins-plex.md ──
cat > ".docs/news/2026-07-16-nude-sdk-joins-plex.md" << 'PLEX_EOF_11'
# Nude SDK is joining PleX Code

> Originally announced July 16th, 2026 — archived here as the first entry of the NEWS feed.

After careful consideration, NCOM Systems has made the decision to officially transition and migrate `Nude SDK` as part of PleX Code.

## What does this mean?

No need to sweat! NCOM Nude SDK will push an update to automatically transition Nude to NATIVE PleXcode, without you lifting a finger.

Any current `Nude SDK` projects will **not** be affected — they will simply now have `.plx` / `.plexcode` file types. `.att` and `.tag` files will automatically migrate asset calls, and any `Hail | Nude` will be **built in**, `UI | [""]`!

---

*The original note still lives in the docs as [Nude](../Nude.md).*
PLEX_EOF_11

# ── FILE 12/13: .docs/news/2026-07-08-the-future-of-ads-shouldnt-interrupt-us.md ──
cat > ".docs/news/2026-07-08-the-future-of-ads-shouldnt-interrupt-us.md" << 'PLEX_EOF_12'
# The Future Of Ads Shouldn't Interrupt Us — It Should Understand Us

![The Ad Split: Attention vs. Value — today's chaotic, ignored interruption ads on one side; tomorrow's relevant, helpful contextual connections on the other.](ad-split-attention-vs-value.png)

> **Originally published on Medium — July 8, 2026:** [medium.com/@saidienewara](https://medium.com/@saidienewara/the-future-of-ads-shouldnt-interrupt-us-it-should-understand-us-8550547c2bb8). Reposted here for the NEWS archive — comments are open below.

*Why I'm building NCOM Systems, what I believe technology has forgotten, and where I hope this journey leads.*

## Technology Was Supposed to Make Life Better

Growing up, I imagined a future where technology worked quietly in the background. I imagined computers that understood context, information that appeared exactly when it was needed, and digital experiences that blended naturally into everyday life instead of constantly competing for our attention. Technology wasn't supposed to distract us — it was supposed to empower us.

Instead, we've built an internet driven by interruption. Every website competes for another click, every app fights for another notification, and every advertisement demands another few seconds of our attention. Somewhere along the way, technology stopped asking, *"How can I help?"* and started asking, *"How can I keep someone looking?"*

I don't believe that's the future we're meant to build.

## The Beginning of NCOM Systems

NCOM Systems wasn't born from a desire to create another startup. It began with a question that has stayed with me for years:

> **What if technology understood the world around us instead of simply displaying information?**

I've always been fascinated by the intersection of software, artificial intelligence, 3D graphics, design, and emerging technologies. Every project I worked on eventually led me back to that same question. The more I explored, the more I realized that the technology itself wasn't the problem. The way we were using it was.

For me, NCOM Systems represents more than a company. It's a long-term commitment to building technology that feels intuitive, respectful, and genuinely useful. It's about creating experiences that work with people instead of competing for their attention.

I'm still early in this journey, and I have a great deal to learn. But every prototype, every late night, and every conversation with mentors brings that vision one step closer.

## I Don't Believe the Future Needs More Advertising

This may sound unusual coming from someone building technology for businesses, but I don't believe the future needs more advertisements.

I believe it needs better experiences.

Today's advertising model is built around interruption. Businesses pay for visibility, platforms sell attention, and users are expected to tolerate endless promotions while trying to accomplish something else. Even when advertisements are relevant, they're often delivered at the wrong time and in the wrong way.

The result is a system where businesses spend significant resources trying to be noticed, users become overwhelmed by constant distractions, and everyone accepts this as normal simply because it's become familiar.

We can do better.

## The Future Should Be Contextual

Imagine a world where technology understands ***when*** information is actually helpful.

You're finishing a long drive, and your phone quietly lets you know there's a highly rated restaurant a few minutes away that's open, has available seating, and matches your preferences.

You're standing outside a local business and, with your permission, you're able to instantly browse today's menu, available products, business hours, or services without downloading another app or searching through multiple websites.

The experience doesn't interrupt you. It doesn't manipulate you. It simply provides useful information because that information has become relevant.

That's a fundamentally different philosophy.

The future shouldn't be about building smarter advertisements. It should be about creating smarter experiences.

> Every generation of computing has changed the way we see information. I believe the next generation won't be defined by another screen — it will be defined by technology that knows what information matters, when it matters, and how it should appear.

## Helping Businesses Be Helpful

Local businesses work incredibly hard to serve their communities, yet many struggle to manage disconnected websites, outdated information, multiple social media accounts, online ordering systems, and expensive advertising platforms that often produce disappointing results.

I believe businesses deserve better tools — not tools that simply shout louder than everyone else, but tools that make it easier for customers to discover useful information naturally.

Instead of paying for someone's attention, businesses should be able to provide meaningful experiences that people genuinely appreciate. When technology helps create that connection, everyone benefits.

That's the kind of future I want to contribute to.

## Looking Beyond Today's Screens

One of the areas that excites me most is spatial computing — not because it's the latest trend, but because I believe it represents a shift in how we'll interact with technology over the coming decades.

Computers have steadily become smaller and more personal, evolving from desktops to laptops, from laptops to smartphones, and now toward wearable devices and augmented reality. I believe the next major step isn't about adding more screens to our lives. It's about making technology aware of the environments around us so that digital information feels like a natural extension of the physical world.

Whether that future arrives through augmented reality, wearable devices, or technologies we haven't yet imagined, I believe context will become more important than screens themselves.

## The World Should Be The Operating System

> **"The world should be the operating system — not the operating system be the world."**

For decades, we have designed technology around the idea that humans must enter digital spaces to access information. We open applications, search through menus, navigate websites, and move between countless disconnected experiences just to accomplish simple tasks. The operating system has become the center of our digital lives, but I believe we have been thinking about it backward.

The future of computing should not require people to step away from the world around them just to interact with technology. Instead, technology should understand the world people are already living in. The physical world is already filled with context. A restaurant has a menu, a store has products, a museum has stories, a city has history, and every location has information waiting to be discovered.

The challenge is not creating more information. We already have more information than ever before. The challenge is delivering the right information, at the right moment, in the right way.

The next generation of computing should not be about replacing reality with digital experiences. It should be about enhancing reality with intelligent, helpful experiences that appear naturally when they are needed. People should not have to search for every answer, download another app, or navigate through endless digital systems just to interact with the world around them.

Technology should become a bridge between people and their environment. It should help us better understand the places we visit, the businesses we support, and the experiences we encounter every day.

The future is not about living inside computers. It is about making the world around us more intelligent.

## The Road Ahead

I'm often asked where I hope NCOM Systems will go.

The honest answer is that I have an ambitious long-term vision, but I know meaningful progress starts with practical steps.

My goal is to build technology that helps businesses create better digital experiences today while laying the groundwork for the future of contextual computing tomorrow. I want to continue learning from experienced founders, collaborating with talented people, and building products that solve real problems instead of chasing trends.

If that journey eventually leads to larger innovations in artificial intelligence, spatial computing, or entirely new ways of interacting with the world, then every step along the way will have been worthwhile.

## Why I'm Sharing This

This isn't a product announcement.

It's not an investor pitch.

It's simply an introduction to the ideas that continue to inspire me every day.

I believe technology can be more thoughtful than it is today. I believe businesses and customers deserve experiences built on usefulness instead of interruption. And I believe some of the most meaningful innovations begin with asking simple questions that challenge the assumptions we've grown comfortable with.

Perhaps I'm wrong about some of these ideas. Perhaps they'll evolve into something entirely different over time. That's part of building. Every founder starts with a vision, and every vision grows through curiosity, collaboration, and countless iterations.

## A Personal Commitment

NCOM Systems is still in its early chapters, and so am I. There is an enormous amount for me to learn, countless challenges ahead, and many ideas that will change as I continue to grow.

But one principle won't change.

I want to build technology that respects people's attention instead of exploiting it. I want to help businesses succeed by creating experiences people genuinely value. And I want to contribute, in whatever way I can, to a future where technology feels more human, more intuitive, and more connected to the world around us.

This article isn't the end of that story.

It's simply the first page.

```
Article Written by Saidie Newara [ Founder of NCOM Systems ]
If you would like to be part of this please comment.
```

*NCOM Systems [C][TM] 2025*

Tags: NCOM Systems · Advertising · Technology · Entrepreneurship · AI

---

**Reference:** [The Future Of Ads Shouldn't Interrupt Us — It Should Understand Us](https://medium.com/@saidienewara/the-future-of-ads-shouldnt-interrupt-us-it-should-understand-us-8550547c2bb8) — original publication on Medium, July 8, 2026.
PLEX_EOF_12

# ── FILE 13/13: SETUP-PAGES-NEWS.md ──
cat > "SETUP-PAGES-NEWS.md" << 'PLEX_EOF_13'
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
PLEX_EOF_13

# ── permissions ──────────────────────────────────────────────────────────
chmod +x tools/build-manifest.sh tools/news.sh

# ── git: stage + commit everything ───────────────────────────────────────
echo ">> staging all files"
git add .github/workflows/pages.yml .gitignore tools .docs SETUP-PAGES-NEWS.md \
        .docs/news/ad-split-attention-vs-value.png 2>/dev/null || git add -A

if git diff --cached --quiet 2>/dev/null; then
  echo ">> nothing new to commit"
else
  git commit -m "Pages: fix /.docs deploy, add NEWS feed + comments, ads article + hero image"
fi

cat << 'NEXT_STEPS'
────────────────────────────────────────────────────────────────────────
 ALL FILES WRITTEN + COMMITTED.  Left for you (uses your GitHub login):

   1. git push
   2. https://github.com/pfn000/PleX/settings/pages
      → Build and deployment → Source: "GitHub Actions"
   3. Comments (2 min): follow SETUP-PAGES-NEWS.md → Step 3
      (enable Discussions, install giscus, paste ONE category id
      into Docs.PleX.html, push again)

 Your article will be live at:
   https://pfn000.github.io/PleX/#news/2026-07-08-the-future-of-ads-shouldnt-interrupt-us
────────────────────────────────────────────────────────────────────────
NEXT_STEPS
