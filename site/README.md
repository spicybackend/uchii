# Uchii website

The site at <https://uchii.spicybackend.dev>: a home page, the docs and What's new.
Astro, built to plain files in `dist/`, with no trackers, no analytics and nothing
loaded from other sites (the fonts are served from here too).

## Run and build

Needs Node 26 and pnpm (the version is in `package.json`).

```sh
cd site
pnpm install
pnpm dev       # http://localhost:4321, reloads as you edit
pnpm check     # types and Astro files
pnpm build     # writes dist/
pnpm preview   # serves dist/ as the real site would
```

`.github/workflows/site.yml` runs `pnpm check` and `pnpm build`, then puts `dist/` on Cloudflare Pages.
A pull request from a branch in this repository gets a preview at
`https://<branch>.uchii-launcher.pages.dev`, linked in a comment on the pull request and
updated on every push. Pull requests from forks only build: they get no secrets.

## Where things come from

The site is built from the app's own files, so it never tells a different story:

| What | From |
|---|---|
| Version number | `app/project.godot` (`src/lib/site.ts`) |
| What's new | `CHANGELOG.md`, one card per `## ` heading (`src/lib/changelog.ts`) |
| Screenshots | `docs/images/*.webp`, the README's pictures, resized at build time (`src/lib/shots.ts`) |
| Made-up game art | `design/demo/` (`src/lib/art.ts`) |
| App icon | `app/icon.svg`; `public/favicon.svg` is a copy of it |

Retake a screenshot in `docs/images` and the next build uses it. Release a version and the
number, the download buttons and What's new follow.

## Content

- Docs pages: `src/content/docs/*.md`. The frontmatter has `title`, `description` and `order`.
  The menu groups and icons are in `src/lib/docs.ts`; add a new page there too.
- Markdown can carry a few small marks as plain HTML, which `src/lib/docs.ts` gives their icons:
  - status pills: `<span class="pill tested">`, `should`, `starts` or `early`
  - callouts: `<p class="callout note">`, `tip` or `warn`
  - a boxed part: `<div class="box" data-icon="linux-logo-bold">`, with a blank line inside
  - controller buttons and keys: `<kbd class="glyph">A</kbd>`, `<kbd class="glyph wide">LB</kbd>`, `<kbd>Enter</kbd>`,
    and any Phosphor icon as `<i data-icon="plus-bold"></i>`
  - a `## Next` list of links becomes link cards by itself.
- Home page parts: `src/components/home/`. Words on screen follow AGENTS.md: short, friendly, sentence case.

## Look

- Colours are CSS variables in `src/styles/global.css`, from the brand (`design/site/site-a.pen`).
  For now the site is light only: the dark styles stay in the code but are left out of the
  build, and dark screenshots aren't used. Set `darkMode` to `true` in `src/lib/theme.mjs`
  to follow the reader's system setting again.
- Markdown styles: `src/styles/prose.css`.
- Tiles and cards are plain panels; the pastel tints are only for small round badges and pills.
- Icons are [Phosphor](https://phosphoricons.com), inlined at build time from `@phosphor-icons/core`.

## Pictures in `public/`

- `favicon-32.png` and `apple-touch-icon.png` are `app/icon.svg` at 32 and 180 pixels; the second sits on paper with a margin, as iPhones
  paint see-through parts black.

## Share pictures

Every page has its own link-preview picture (1200 x 630 PNG), drawn at build time so it never
drifts from the page: the home page with a close-up of `docs/images/home-light.webp`, one for each
docs page with its title, line and icon, the docs index, What's new with the newest version from
`CHANGELOG.md`, and a plain one for any other page. `/og.png`, the old address, still shows the home picture.

- Where they are: `/og/index.png`, `/og/docs.png`, `/og/docs/<page>.png`, `/og/whats-new.png`, `/og/site.png`.
- Which page uses which, and the words that describe each picture: `src/lib/og/index.ts`.
  Pages pass theirs to `Base.astro` as `ogImage` and `ogImageAlt`.
- The designs: `src/lib/og/cards.ts`. Colours are read from `global.css`, so they follow the brand.
- Drawing: `src/lib/og/draw.ts`, with [satori](https://github.com/vercel/satori) (layout to SVG) and
  [resvg](https://github.com/yisibl/resvg-js) (SVG to PNG). Satori can't read WOFF2, so the static
  `@fontsource/nunito` stays on 5.x, the last with WOFF files.
- To look at one, run `pnpm dev` and open <http://localhost:4321/og/docs/install.png>, or `pnpm build`
  and open `dist/og/`. Words should stay 28px or more and keep 100px or more from the left and right.

`sitemap-index.xml` is made by `@astrojs/sitemap` (without the 404 page and the pictures), and
`public/robots.txt` points to it.

## Licences

The site is GPL-3.0, like Uchii. What it ships from others:

| | Licence |
|---|---|
| Nunito, JetBrains Mono (fonts) | SIL OFL 1.1 |
| Phosphor Icons | MIT |
| Steam and Epic Games logos (Simple Icons) | CC0-1.0 |
| Heroic Games Launcher logo | GPL-3.0 |
| Astro, marked, @astrojs/sitemap | MIT, used to build; not shipped |
| satori, resvg-js | MPL-2.0, used to build; not shipped |
| sharp | Apache-2.0, used to build; not shipped |

`public/licences.txt` holds all of their notices and is linked from the footer. Update it when
something is added. `public/fonts-licence.txt` is the older file with only the fonts, kept so its
address still works. Sources of the launcher logos: `src/assets/brands/README.md`.
