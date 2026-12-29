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
  Light and dark follow the reader's system setting.
- Markdown styles: `src/styles/prose.css`.
- Tiles and cards are plain panels; the pastel tints are only for small round badges and pills.
- Icons are [Phosphor](https://phosphoricons.com), inlined at build time from `@phosphor-icons/core`.

## Pictures in `public/`

- `favicon-32.png` and `apple-touch-icon.png` are `app/icon.svg` at 32 and 180 pixels (ImageMagick).
- `og.png` (1200 x 630, for link previews) shows the icon, the name, "All your games, at home." and
  `docs/images/home-light.webp`. Make it again by hand when the look changes.

## Licences

The site is GPL-3.0, like Uchii. What it ships from others:

| | Licence |
|---|---|
| Nunito, JetBrains Mono (fonts) | SIL OFL 1.1 |
| Phosphor Icons | MIT |
| Steam and Epic Games logos (Simple Icons) | CC0-1.0 |
| Heroic Games Launcher logo | GPL-3.0 |
| Astro, marked | MIT, used to build; not shipped |

`public/licences.txt` holds all of their notices and is linked from the footer. Update it when
something is added. `public/fonts-licence.txt` is the older file with only the fonts, kept so its
address still works. Sources of the launcher logos: `src/assets/brands/README.md`.
