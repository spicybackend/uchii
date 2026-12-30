import { Marked, type Tokens } from 'marked';
import { iconSvg } from './icons';

// The docs menu: three groups, each page with its icon and the accent of its badge.
import type { Accent } from './accents';
export const groups: { label: string; slugs: string[] }[] = [
  { label: 'Get started', slugs: ['install', 'steam', 'controls'] },
  { label: 'Using Uchii', slugs: ['home', 'emulated', 'emulated-play', 'look', 'quick-settings', 'accounts', 'romm'] },
  { label: 'More', slugs: ['update-remove', 'troubleshooting', 'privacy'] },
];
export const looks: Record<string, { icon: string; tint: Accent }> = {
  install: { icon: 'download-simple-bold', tint: 'pool' },
  steam: { icon: 'books-bold', tint: 'amber' },
  controls: { icon: 'game-controller-bold', tint: 'lime' },
  home: { icon: 'house-bold', tint: 'red' },
  emulated: { icon: 'joystick-bold', tint: 'purple' },
  'emulated-play': { icon: 'floppy-disk-bold', tint: 'lime' },
  look: { icon: 'palette-bold', tint: 'pink' },
  'quick-settings': { icon: 'sliders-horizontal-bold', tint: 'orange' },
  accounts: { icon: 'key-bold', tint: 'amber' },
  romm: { icon: 'hard-drives-bold', tint: 'pool' },
  'update-remove': { icon: 'arrows-clockwise-bold', tint: 'pool' },
  troubleshooting: { icon: 'lifebuoy-bold', tint: 'red' },
  privacy: { icon: 'shield-check-bold', tint: 'lime' },
};
/** The line under "Docs", on the docs index and its link preview. */
export const docsIntro = 'Short guides to put Uchii on your device, find your way round and fix what goes wrong.';
export const groupOf = (slug: string) => groups.find((g) => g.slugs.includes(slug))?.label ?? 'Docs';
/** Every doc in menu order, so previous and next follow the sidebar. */
export const order = groups.flatMap((g) => g.slugs);

export type Heading = { depth: number; id: string; text: string };

/** The same ids GitHub gives headings, so links such as #linux-handhelds keep working. */
export function slugify(text: string): string {
  return text
    .toLowerCase()
    .trim()
    .replace(/<[^>]+>/g, '')
    .replace(/[^\p{L}\p{N}\s-]/gu, '')
    .replace(/\s/g, '-');
}

const escapeHtml = (s: string) =>
  s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
const plain = (html: string) =>
  html
    .replace(/<[^>]+>/g, '')
    .replace(/&amp;/g, '&')
    .replace(/&#39;|&apos;/g, "'")
    .replace(/&quot;/g, '"')
    .trim();

const codeNames: Record<string, string> = { sh: 'Terminal', bash: 'Terminal', shell: 'Terminal', yaml: 'docker-compose.yml', text: 'Folders' };

// Small marks written into the Markdown as plain HTML, given their icon here so
// the Markdown stays short: status pills, callouts and the boxed section.
const pillIcons: Record<string, string> = {
  tested: 'check-circle-bold',
  should: 'question-bold',
  starts: 'power-bold',
  early: 'flask-bold',
};
const calloutIcons: Record<string, string> = { note: 'info-bold', tip: 'lightbulb-bold', warn: 'warning-bold' };

function decorate(html: string): string {
  return (
    html
      // <i data-icon="plus-bold"></i> becomes the inline Phosphor icon.
      .replace(/<i data-icon="([a-z0-9-]+)"><\/i>/g, (_, name: string) => iconSvg(name, 16))
      .replace(
        /<span class="pill ([a-z]+)">/g,
        (m, kind: string) => `${m}${pillIcons[kind] ? iconSvg(pillIcons[kind], 16, 'icon pill-icon') : ''}`,
      )
      .replace(
        /<p class="callout ([a-z]+)">/g,
        (m, kind: string) =>
          `${m}<span class="callout-badge">${iconSvg(calloutIcons[kind] ?? 'info-bold', 18)}</span><span>`,
      )
      .replace(/(<p class="callout [a-z]+">[\s\S]*?)<\/p>/g, '$1</span></p>')
      .replace(
        /(<div class="box" data-icon="([a-z0-9-]+)">\s*<h3[^>]*>)/g,
        (_, start: string, name: string) => `${start}<span class="box-badge">${iconSvg(name, 18)}</span>`,
      )
      // The list under "Next" turns into link cards: the link is the title, the rest the line under it.
      .replace(/(<h2 id="next">[\s\S]*?<\/h2>\s*)<ul>([\s\S]*?)<\/ul>/, (_, head: string, items: string) => {
        const cards = [...items.matchAll(/<li><a href="([^"]+)">([\s\S]*?)<\/a>([\s\S]*?)<\/li>/g)].map(
          ([, href, title, rest]) => {
            const line = rest.trim().replace(/^[,:]\s*/, '');
            const desc = line.charAt(0).toUpperCase() + line.slice(1);
            return `<li><a class="next-card" href="${href}"><span class="next-title">${title}${iconSvg('arrow-right-bold', 18)}</span><span class="next-desc">${desc}</span></a></li>`;
          },
        );
        return `${head}<ul class="next-cards">${cards.join('')}</ul>`;
      })
  );
}

/** Markdown to HTML with the site's code wells and tables, plus the headings for "On this page". */
export function renderDoc(markdown: string): { html: string; headings: Heading[] } {
  const headings: Heading[] = [];
  // A page can have two headings with the same words, such as "Linux" under both
  // Update and Remove. The second becomes linux-2, so every link lands on its own.
  const seen = new Set<string>();
  const unique = (base: string) => {
    let id = base;
    for (let n = 2; seen.has(id); n++) id = `${base}-${n}`;
    seen.add(id);
    return id;
  };
  const marked = new Marked({ gfm: true });
  marked.use({
    renderer: {
      heading({ tokens, depth }: Tokens.Heading) {
        const inner = this.parser.parseInline(tokens);
        const text = plain(inner);
        const id = unique(slugify(text));
        if (depth === 2 || depth === 3) headings.push({ depth, id, text });
        return `<h${depth} id="${id}">${inner}</h${depth}>\n`;
      },
      code({ text, lang }: Tokens.Code) {
        const name = codeNames[lang ?? ''] ?? 'Code';
        // The copy button starts hidden; scripts/copy.ts shows it when it can work.
        return `<div class="code-well" data-code>
<div class="code-head"><span class="code-lang">${iconSvg('terminal-window-bold', 16)}${name}</span><button class="code-copy" type="button" data-copy hidden>${iconSvg('copy-bold', 16)}<span data-copy-label>Copy</span></button></div>
<div class="code-area" tabindex="0" role="region" aria-label="${name} lines"><pre><code>${escapeHtml(text)}</code></pre></div>
</div>\n`;
      },
      table(token: Tokens.Table) {
        const head = token.header.map((c) => this.parser.parseInline(c.tokens));
        const kind = slugify(plain(head[0] ?? '')) || 'plain';
        // The roles are spelt out because phones show the rows stacked, and a table
        // that is not drawn as one can lose its meaning for screen readers.
        const th = head.map((h) => `<th role="columnheader" scope="col">${h}</th>`).join('');
        const rows = token.rows
          .map(
            (row) =>
              `<tr role="row">${row
                .map(
                  (c, i) =>
                    `<td role="cell" data-label="${escapeHtml(plain(head[i] ?? ''))}">${this.parser.parseInline(c.tokens)}</td>`,
                )
                .join('')}</tr>`,
          )
          .join('\n');
        return `<div class="table-wrap table-${kind}"><table role="table"><thead role="rowgroup"><tr role="row">${th}</tr></thead><tbody role="rowgroup">${rows}</tbody></table></div>\n`;
      },
    },
  });
  const html = decorate(marked.parse(markdown, { async: false }));
  return { html, headings };
}
