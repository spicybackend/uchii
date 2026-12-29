import { Marked } from 'marked';
import { changelog } from './site';

// CHANGELOG.md, read at build time: one entry per "## " heading, each with an
// optional intro and its "### Added / Changed / Fixed / Removed" lists.

export type ChangeKind = 'added' | 'changed' | 'fixed' | 'removed' | 'known' | 'other';
export type ChangeGroup = { title: string; kind: ChangeKind; items: string[] };
export type Release = {
  /** Empty for "Unreleased". */
  version: string;
  /** ISO date as written, such as 2026-12-29. */
  date?: string;
  intro: string;
  groups: ChangeGroup[];
};

const marked = new Marked({ gfm: true });
const kinds: Record<string, ChangeKind> = {
  added: 'added',
  changed: 'changed',
  fixed: 'fixed',
  removed: 'removed',
  'known issues': 'known',
};

function parse(text: string): Release[] {
  const parts = text.split(/^## /m).slice(1);
  return parts.map((part) => {
    const [headLine = '', ...rest] = part.split('\n');
    const body = rest.join('\n');
    const head = headLine.trim();
    const match = head.match(/^\[?(\d+\.\d+\.\d+[^\]\s]*)\]?(?:\s*-\s*(\d{4}-\d{2}-\d{2}))?/);
    const [introText = '', ...sections] = body.split(/^### /m);
    const groups = sections.map((section) => {
      const [titleLine = '', ...lines] = section.split('\n');
      const title = titleLine.trim();
      const items = lines
        .join('\n')
        .split(/^- /m)
        .slice(1)
        .map((item) => marked.parseInline(item.replace(/\s+/g, ' ').trim(), { async: false }));
      return { title, kind: kinds[title.toLowerCase()] ?? 'other', items };
    });
    return {
      version: match?.[1] ?? '',
      date: match?.[2],
      intro: introText.trim() ? marked.parse(introText.trim(), { async: false }) : '',
      groups,
    };
  });
}

export const releases = parse(changelog);
export const unreleased = releases.find((r) => !r.version);
export const released = releases.filter((r) => r.version);

/** 2026-12-29 becomes "29 December 2026" (or "29 Dec 2026"), the way people here write dates. */
export function longDate(iso: string, month: 'long' | 'short' = 'long'): string {
  const [y, m, d] = iso.split('-').map(Number);
  return new Date(Date.UTC(y ?? 1970, (m ?? 1) - 1, d ?? 1)).toLocaleDateString('en-NZ', {
    day: 'numeric',
    month,
    year: 'numeric',
    timeZone: 'UTC',
  });
}
