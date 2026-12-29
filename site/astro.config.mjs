import { fileURLToPath } from 'node:url';
import sitemap from '@astrojs/sitemap';
import { defineConfig } from 'astro/config';
import { darkMode, lightOnly } from './src/lib/theme.mjs';

// The site lives inside the app's repository and uses its pictures, changelog
// and demo art directly, so they never drift from what the README shows.
const repoRoot = fileURLToPath(new URL('..', import.meta.url));

export default defineConfig({
  site: 'https://uchii.spicybackend.dev',
  // Pages are folders with an index.html; links always end in a slash, but the
  // preview server should still answer /docs as well as /docs/.
  trailingSlash: 'ignore',
  // Scoped styles carry a data attribute, so they win over the global sheet regardless of load order.
  scopedStyleStrategy: 'attribute',
  // The 404 page and the link-preview pictures are not pages to search for.
  integrations: [sitemap({ filter: (page) => !/^\/(404|og)(\/|\.|$)/.test(new URL(page).pathname) })],
  vite: {
    server: { fs: { allow: [repoRoot] } },
    // Light only for now: the dark styles are left out of the built CSS (src/lib/theme.mjs).
    css: { postcss: { plugins: darkMode ? [] : [lightOnly()] } },
  },
});
