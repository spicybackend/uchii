import { longDate, released } from '../changelog';
import { docsIntro, looks, order } from '../docs';
import { version } from '../site';
import { newsCounts, type Card } from './index';
import { appIcon, colour, h, H, icon, img, paper, shot, streaks, W, type El, type Kid } from './draw';

// The designs of the link-preview pictures. Light theme only: previews sit on
// all sorts of backgrounds, and the paper and Pool blue are the brand.
// Words stay 26px or more, so they still read when a preview is 500px wide, and
// what matters keeps 100px or more from the left and right, for previews cut to a square-ish shape.

const text = colour('text');
const muted = colour('muted');
const CARD = 40; // The card's inset from the picture's edge.
const PAD = 88; // From the card's edge to the words: 128px from the picture's edge.

/** The dotted paper with the white card on it. */
function canvas(...kids: Kid[]): El {
  return h(
    'div',
    { position: 'relative', width: W, height: H, fontFamily: 'Nunito', color: text },
    img(paper(), W, H, { position: 'absolute', left: 0, top: 0 }),
    h(
      'div',
      {
        position: 'absolute',
        left: CARD,
        top: CARD,
        width: W - 2 * CARD,
        height: H - 2 * CARD,
        borderRadius: 44,
        background: colour('panel'),
        boxShadow: '0 6px 24px rgba(59, 31, 20, 0.15)',
        overflow: 'hidden',
      },
      ...kids,
    ),
  );
}

/** "Uchii" with amber and lime dots on the i's, like the Wordmark component. */
function wordmark(size: number): El {
  const dot = Math.round(size * 0.21);
  const i = (fill: string) =>
    h(
      'div',
      { position: 'relative', justifyContent: 'center' },
      h('div', {}, 'ı'),
      h('div', { position: 'absolute', top: Math.round(size * 0.025), width: dot, height: dot, borderRadius: dot, background: fill }),
    );
  return h(
    'div',
    { fontSize: size, fontWeight: 900, lineHeight: 1, letterSpacing: -0.01 * size, color: text },
    h('div', {}, 'Uch'),
    i(colour('amber')),
    i(colour('lime')),
  );
}

function lockup(iconSize: number, wordSize: number): El {
  return h(
    'div',
    { alignItems: 'center', gap: Math.round(iconSize * 0.24) },
    img(appIcon, iconSize, iconSize, { borderRadius: Math.round(iconSize * 0.28) }),
    wordmark(wordSize),
  );
}

/** A round tinted badge with an icon, as on the docs cards. */
function badge(name: string, tint: string, size: number, fill = text): El {
  const inner = Math.round(size * 0.52);
  return h(
    'div',
    { width: size, height: size, borderRadius: size, background: colour(tint), alignItems: 'center', justifyContent: 'center', flexShrink: 0 },
    img(icon(name, fill), inner, inner),
  );
}

/** A small label pill with an optional icon, as the site's pills. */
function pill(label: string, tint: string, iconName?: string, fill = text): El {
  return h(
    'div',
    {
      alignItems: 'center',
      gap: 10,
      padding: iconName ? '8px 22px 8px 14px' : '8px 22px',
      borderRadius: 999,
      background: colour(tint),
      fontSize: 28,
      fontWeight: 800,
      lineHeight: 1.2,
    },
    iconName ? img(icon(iconName, fill), 30, 30) : null,
    h('div', {}, label),
  );
}

/** The column inside the card for the text-led pictures. */
function body(...kids: Kid[]): El {
  return h('div', { position: 'absolute', left: PAD, right: PAD, top: 56, bottom: 60, flexDirection: 'column' }, ...kids);
}

const title = (words: string, size: number, lines = 2) =>
  h('div', { display: 'block', fontSize: size, fontWeight: 900, lineHeight: 1.1, letterSpacing: -0.01 * size, lineClamp: lines, textWrap: 'balance' }, words);

const line = (words: string, size: number, lines: number) =>
  h('div', { display: 'block', fontSize: size, fontWeight: 700, lineHeight: 1.36, color: muted, lineClamp: lines, textWrap: 'balance' }, words);

/** The page's address under the card's words, small; empty for the site itself. */
const address = (path: string) => h('div', { fontSize: 28, fontWeight: 800, color: muted }, `uchii.spicybackend.dev${path}`);

async function home(): Promise<El> {
  // A close-up of the screenshot: the banner and the first row of tiles, big enough
  // to read. The crop ends between two chips on the banner, and the sliver of the
  // next card in the row is painted out, so nothing at the edge looks cut by accident.
  const crop = { left: 16, top: 16, width: 640, height: 704 };
  const sh = 410;
  const sw = Math.round((sh * crop.width) / crop.height);
  const pic = await shot('home-light.webp', crop, sw, sh, { left: 599, top: 506, from: { x: 598, y: 610 } });
  const panelW = sw + 60;
  const panelH = H - 2 * CARD - 64;
  return canvas(
    h(
      'div',
      { position: 'absolute', left: PAD - 8, top: 0, bottom: 0, width: 540, flexDirection: 'column', justifyContent: 'center' },
      lockup(88, 76),
      h(
        'div',
        { flexDirection: 'column', marginTop: 44, fontSize: 60, fontWeight: 900, lineHeight: 1.1, letterSpacing: -0.6 },
        h('div', {}, 'All your games,'),
        h('div', {}, 'at home.'),
      ),
      h(
        'div',
        { flexDirection: 'column', marginTop: 22, fontSize: 28, fontWeight: 800, lineHeight: 1.36, color: muted },
        h('div', {}, 'A cosy home screen for handheld PCs.'),
        h('div', {}, 'Free, for Linux and Windows.'),
      ),
    ),
    h(
      'div',
      {
        position: 'absolute',
        right: 32,
        top: 32,
        width: panelW,
        height: panelH,
        borderRadius: 32,
        background: colour('pool'),
        alignItems: 'center',
        justifyContent: 'center',
        overflow: 'hidden',
      },
      img(streaks(panelW, panelH, 14, 7), panelW, panelH, { position: 'absolute', left: 0, top: 0 }),
      img(pic, sw, sh, { borderRadius: 22, boxShadow: '0 12px 32px rgba(0, 50, 80, 0.3)' }),
    ),
  );
}

function doc(slug: string, words: string, description: string): El {
  const look = looks[slug] ?? { icon: 'file-text-bold', tint: 'pool' as const };
  // Longer titles step down a size; two lines is the most either way.
  const size = words.length > 22 ? 60 : 72;
  return canvas(
    body(
      h('div', { alignItems: 'center', gap: 20 }, lockup(52, 44), pill('Docs', 'pool-soft', 'book-open-bold')),
      h(
        'div',
        { flexGrow: 1, alignItems: 'center', gap: 56 },
        h('div', { flexGrow: 1, flexShrink: 1, flexBasis: 0, flexDirection: 'column', gap: 18 }, title(words, size), line(description, 32, 3)),
        badge(look.icon, `${look.tint}-soft`, 196),
      ),
      address(`/docs/${slug}/`),
    ),
  );
}

function docs(): El {
  return canvas(
    body(
      h('div', { alignItems: 'center', justifyContent: 'space-between' }, lockup(52, 44), pill(`Version ${version}`, 'orange-soft', 'tag-bold')),
      h(
        'div',
        { flexGrow: 1, flexDirection: 'column', justifyContent: 'center', gap: 16 },
        title('Docs', 88, 1),
        h('div', { width: 880 }, line(docsIntro, 34, 2)),
      ),
      // One badge for each guide, as wide as the words above them.
      h(
        'div',
        { justifyContent: 'space-between' },
        ...order.map((slug) => {
          const look = looks[slug] ?? { icon: 'file-text-bold', tint: 'pool' as const };
          return badge(look.icon, `${look.tint}-soft`, 72);
        }),
      ),
    ),
  );
}

// The same icons and tints as the change headings on the What's new page.
const kinds = {
  added: { icon: 'plus-circle-bold', tint: 'lime-soft', line: 'lime-line' },
  changed: { icon: 'arrows-clockwise-bold', tint: 'pool-soft', line: 'pool' },
  fixed: { icon: 'wrench-bold', tint: 'amber-soft', line: 'amber-line' },
  removed: { icon: 'minus-circle-bold', tint: 'orange-soft', line: 'orange' },
};

function news(): El {
  const latest = released[0];
  const date = latest?.date ? longDate(latest.date) : '';
  return canvas(
    body(
      lockup(52, 44),
      h(
        'div',
        { flexGrow: 1, alignItems: 'center', gap: 56 },
        h(
          'div',
          { flexGrow: 1, flexShrink: 1, flexBasis: 0, flexDirection: 'column', gap: 16 },
          title("What's new", 88, 1),
          latest
            ? h(
                'div',
                { alignItems: 'baseline', gap: 18, flexWrap: 'wrap' },
                h('div', { fontSize: 40, fontWeight: 900 }, `Version ${latest.version}`),
                date ? h('div', { fontSize: 30, fontWeight: 700, color: muted }, date) : null,
              )
            : null,
          newsCounts.length
            ? h(
                'div',
                { gap: 12, marginTop: 14, flexWrap: 'wrap' },
                ...newsCounts.map((k) => pill(`${k.count} ${k.word}`, kinds[k.kind].tint, kinds[k.kind].icon, colour(kinds[k.kind].line))),
              )
            : null,
        ),
        badge('sparkle-bold', 'pool-soft', 196, colour('pool')),
      ),
      address('/whats-new/'),
    ),
  );
}

function fallback(): El {
  return canvas(
    h(
      'div',
      { position: 'absolute', left: PAD, right: PAD, top: 56, bottom: 60, flexDirection: 'column', alignItems: 'center' },
      h(
        'div',
        { flexGrow: 1, flexDirection: 'column', alignItems: 'center', justifyContent: 'center', gap: 40 },
        lockup(152, 136),
        h('div', { fontSize: 40, fontWeight: 800, color: muted }, 'A cosy home screen for handheld PCs.'),
      ),
      address(''),
    ),
  );
}

export async function layout(card: Card): Promise<El> {
  switch (card.kind) {
    case 'home':
      return home();
    case 'doc':
      return doc(card.slug, card.title, card.description);
    case 'docs':
      return docs();
    case 'news':
      return news();
    case 'site':
      return fallback();
  }
}
