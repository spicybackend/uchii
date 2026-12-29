import { released } from '../changelog';

// Where each page's link-preview picture is, and what it shows in words. The
// pictures themselves are drawn at build time (cards.ts, pages/og/[...slug].png.ts).

export type Card =
  | { kind: 'home' }
  | { kind: 'docs' }
  | { kind: 'news' }
  | { kind: 'site' }
  | { kind: 'doc'; slug: string; title: string; description: string };

export type OgImage = { path: string; alt: string };

const latest = released[0];

/** How many lines the newest release has under Added, Changed, Fixed and Removed, with the word each gets. */
export const newsCounts = (['added', 'changed', 'fixed', 'removed'] as const)
  .map((kind) => ({
    kind,
    word: kind === 'added' ? 'new' : kind,
    count: latest?.groups.filter((g) => g.kind === kind).reduce((n, g) => n + g.items.length, 0) ?? 0,
  }))
  .filter((k) => k.count > 0);

export const og = {
  home: {
    path: '/og/index.png',
    alt: 'The Uchii icon and name, the words "All your games, at home." and a close-up of its home screen: a big game banner over a row of game tiles.',
  },
  docs: {
    path: '/og/docs.png',
    alt: 'Uchii docs: short guides to put Uchii on your device, find your way round and fix what goes wrong, with an icon for each guide.',
  },
  news: {
    path: '/og/whats-new.png',
    alt: latest
      ? `What's new in Uchii: version ${latest.version}, ${newsCounts.map((k) => `${k.count} ${k.word}`).join(', ')}.`
      : "What's new in Uchii.",
  },
  site: {
    path: '/og/site.png',
    alt: 'The Uchii icon and name, with the words "A cosy home screen for handheld PCs."',
  },
  doc: (slug: string, title: string, description: string): OgImage => ({
    path: `/og/docs/${slug}.png`,
    alt: `Uchii docs: ${title}. ${description}`,
  }),
} satisfies Record<string, OgImage | ((...args: never[]) => OgImage)>;

/** The route parameter of a picture: /og/docs/install.png becomes docs/install. */
export const slugOf = (path: string) => path.replace(/^\/og\//, '').replace(/\.png$/, '');
