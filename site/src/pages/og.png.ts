import type { APIRoute } from 'astro';
import { layout } from '../lib/og/cards';
import { toPng } from '../lib/og/draw';

// The address every page used before each had its own picture. Old shares
// still point here, so it keeps serving the home page's picture.
export const GET: APIRoute = async () => {
  const png = await toPng(await layout({ kind: 'home' }));
  return new Response(png, { headers: { 'Content-Type': 'image/png' } });
};
