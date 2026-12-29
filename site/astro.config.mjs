import { fileURLToPath } from 'node:url';
import { defineConfig } from 'astro/config';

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
  vite: {
    server: { fs: { allow: [repoRoot] } },
  },
});
