import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { Resvg } from '@resvg/resvg-js';
import satori from 'satori';
import sharp from 'sharp';
import { iconBody } from '../icons';
import { rain } from '../rain';

// The tools for the link-preview pictures: a tiny element builder for satori,
// the brand colours and fonts, and the step from layout to PNG. Everything is
// read from files in the repository, so a build needs no network.
// Astro builds from site/, and bundling moves this file, so go from the working folder.
const site = process.cwd();
const repoRoot = resolve(site, '..');

export const W = 1200;
export const H = 630;

// The light colours from global.css, read from the file so the pictures follow the brand.
const css = readFileSync(resolve(site, 'src/styles/global.css'), 'utf8');
const lightBlock = css.slice(css.indexOf(':root'), css.indexOf('@media'));
const tokens = Object.fromEntries([...lightBlock.matchAll(/--([a-z-]+):\s*(#[0-9a-f]{3,8})\b/gi)].map((m) => [m[1], m[2]]));
export function colour(name: string): string {
  const value = tokens[name];
  if (!value) throw new Error(`No colour --${name} in global.css`);
  return value;
}

// Satori reads WOFF but not WOFF2, and wants one file for each weight: the
// static Nunito from @fontsource/nunito (5.x, the last with WOFF files).
const fontFile = (weight: number) =>
  readFileSync(resolve(site, `node_modules/@fontsource/nunito/files/nunito-latin-${weight}-normal.woff`));
const fonts = ([700, 800, 900] as const).map((weight) => ({
  name: 'Nunito',
  data: fontFile(weight),
  weight,
  style: 'normal' as const,
}));

export type Style = Record<string, string | number>;
export type El = { type: string; props: { style?: Style; children?: Kid[]; [key: string]: unknown } };
export type Kid = El | string | null | false | undefined;

/** A satori element; boxes are flex boxes unless they say otherwise. */
export function h(type: string, style: Style, ...children: Kid[]): El {
  const kids = children.filter((k) => k !== null && k !== false && k !== undefined);
  return { type, props: { style: type === 'div' ? { display: 'flex', ...style } : style, children: kids } };
}

export function img(src: string, width: number, height: number, style: Style = {}): El {
  return { type: 'img', props: { src, width, height, style: { width, height, ...style } } };
}

export const svgUrl = (svg: string) => `data:image/svg+xml;base64,${Buffer.from(svg).toString('base64')}`;

export const appIcon = svgUrl(readFileSync(resolve(repoRoot, 'app/icon.svg'), 'utf8'));

/** A Phosphor icon in one colour. */
export const icon = (name: string, fill: string) =>
  svgUrl(`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 256" fill="${fill}">${iconBody(name)}</svg>`);

/** The dotted paper of the site's background, as one picture. */
export const paper = () =>
  svgUrl(
    `<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}"><defs><pattern id="d" width="28" height="28" patternUnits="userSpaceOnUse" x="14" y="14"><circle cx="14" cy="14" r="2.3" fill="${colour('dot')}"/></pattern></defs><rect width="100%" height="100%" fill="${colour('bg')}"/><rect width="100%" height="100%" fill="url(#d)"/></svg>`,
  );

/** The faint slanted streaks of the site's blue panels. */
export const streaks = (width: number, height: number, count: number, seed: number) =>
  svgUrl(
    rain({ width, height, count, seed })
      .replace('<svg ', `<svg xmlns="http://www.w3.org/2000/svg" width="${width}" height="${height}" `)
      .replace('stroke="currentColor"', 'stroke="#ffffff" stroke-opacity="0.2"'),
  );

/**
 * Part of a screenshot in docs/images, resized to the size it is drawn at, so it stays sharp.
 * `clear` paints the crop right of `left` and below `top` in the background colour found
 * at `from`, to take away a card the crop would cut in half.
 */
export async function shot(
  file: string,
  crop: { left: number; top: number; width: number; height: number },
  width: number,
  height: number,
  clear?: { left: number; top: number; from: { x: number; y: number } },
): Promise<string> {
  const source = sharp(resolve(repoRoot, 'docs/images', file));
  let part = await source.clone().extract(crop).png().toBuffer();
  if (clear) {
    const { data } = await source.clone().extract({ left: clear.from.x, top: clear.from.y, width: 1, height: 1 }).removeAlpha().raw().toBuffer({ resolveWithObject: true });
    const [r = 0, g = 0, b = 0] = data;
    const w = crop.left + crop.width - clear.left;
    const h = crop.top + crop.height - clear.top;
    const patch = await sharp({ create: { width: w, height: h, channels: 3, background: { r, g, b } } }).png().toBuffer();
    part = await sharp(part).composite([{ input: patch, left: clear.left - crop.left, top: clear.top - crop.top }]).png().toBuffer();
  }
  const data = await sharp(part).resize(width, height, { kernel: 'lanczos3' }).png().toBuffer();
  return `data:image/png;base64,${data.toString('base64')}`;
}

/** The layout as a 1200 x 630 PNG. */
export async function toPng(tree: El): Promise<Uint8Array<ArrayBuffer>> {
  // Satori's types ask for a React node; a plain { type, props } tree is what it reads.
  const svg = await satori(tree as never, { width: W, height: H, fonts });
  // Satori turns text into paths, so resvg needs no fonts; skipping the system ones keeps builds the same everywhere.
  const raw = new Resvg(svg, { fitTo: { mode: 'width', value: W }, font: { loadSystemFonts: false } }).render().asPng();
  const out = await sharp(raw).png({ compressionLevel: 9, effort: 10 }).toBuffer();
  return new Uint8Array(out);
}
