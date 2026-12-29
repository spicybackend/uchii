import type { ImageMetadata } from 'astro';

// Made-up games from design/demo, drawn for Uchii's screenshots. Imported, not
// copied, so Astro resizes them: no 1920 px picture ends up in a 120 px tile.
const pictures = import.meta.glob<ImageMetadata>('../../../design/demo/*.{jpg,png}', {
  eager: true,
  import: 'default',
});

function picture(file: string): ImageMetadata {
  const found = Object.entries(pictures).find(([path]) => path.endsWith(`/${file}`));
  if (!found) throw new Error(`Missing demo art: design/demo/${file}`);
  return found[1];
}

const names: Record<string, string> = {
  'crown-of-nine-skies': 'Crown of Nine Skies',
  foldborough: 'Foldborough',
  'fuse-fox': 'Fuse Fox',
  'helix-siege': 'Helix Siege',
  'kickdrum-kid': 'Kickdrum Kid',
  'mudlark-acres': 'Mudlark Acres',
  'ollie-outlaws': 'Ollie Outlaws',
  'pivot-pup': 'Pivot Pup',
  'rattlecap-racers': 'Rattlecap Racers',
  'tengu-fist': 'Tengu Fist',
  'the-hush-ward': 'The Hush Ward',
  underhoard: 'Underhoard',
};

export type Game = {
  name: string;
  /** Wide art, 1920 by 620: what Uchii crops into a tile. */
  hero: ImageMetadata;
  logo: ImageMetadata;
  /** A square cover, as SteamGridDB has them. */
  square: ImageMetadata;
};

export function game(slug: keyof typeof names & string): Game {
  return {
    name: names[slug] ?? slug,
    hero: picture(`${slug}.jpg`),
    logo: picture(`${slug}-logo.png`),
    square: picture(`${slug}-square.jpg`),
  };
}
