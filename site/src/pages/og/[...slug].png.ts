import type { APIRoute, GetStaticPaths } from 'astro';
import { getCollection } from 'astro:content';
import { og, slugOf, type Card } from '../../lib/og';
import { layout } from '../../lib/og/cards';
import { toPng } from '../../lib/og/draw';

// The link-preview pictures, drawn at build time from the docs and the
// changelog, so they always match the pages: /og/index.png, /og/docs/install.png and so on.
export const getStaticPaths = (async () => {
  const docs = await getCollection('docs');
  const cards: { path: string; card: Card }[] = [
    { path: og.home.path, card: { kind: 'home' } },
    { path: og.docs.path, card: { kind: 'docs' } },
    { path: og.news.path, card: { kind: 'news' } },
    { path: og.site.path, card: { kind: 'site' } },
    ...docs.map((d) => ({
      path: og.doc(d.id, d.data.title, d.data.description).path,
      card: { kind: 'doc', slug: d.id, title: d.data.title, description: d.data.description } as const,
    })),
  ];
  return cards.map(({ path, card }) => ({ params: { slug: slugOf(path) }, props: { card } }));
}) satisfies GetStaticPaths;

export const GET: APIRoute = async ({ props }) => {
  const png = await toPng(await layout(props.card as Card));
  return new Response(png, { headers: { 'Content-Type': 'image/png' } });
};
