import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';

// Phosphor, the icon set the app uses. Icons are read at build time and inlined,
// so pages need no icon font or extra request. Astro builds from site/.
const assets = resolve(process.cwd(), 'node_modules/@phosphor-icons/core/assets');
const cache = new Map<string, string>();

/** The inside of a Phosphor icon, such as `house-bold` or `trophy-fill`. */
export function iconBody(name: string): string {
  const hit = cache.get(name);
  if (hit !== undefined) return hit;
  const weight = name.match(/-(bold|fill)$/)?.[1];
  if (!weight) throw new Error(`Icon "${name}" needs a -bold or -fill ending`);
  const svg = readFileSync(resolve(assets, weight, `${name}.svg`), 'utf8');
  const body = svg.replace(/^<svg[^>]*>/, '').replace(/<\/svg>\s*$/, '');
  cache.set(name, body);
  return body;
}

/** A whole inline icon as markup, for HTML built outside Astro components (Markdown). */
export function iconSvg(name: string, size = 20, className = 'icon'): string {
  return `<svg class="${className}" viewBox="0 0 256 256" width="${size}" height="${size}" fill="currentColor" aria-hidden="true">${iconBody(name)}</svg>`;
}
