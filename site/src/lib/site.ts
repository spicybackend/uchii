import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';

// The site is built from the same repository as the app, so the version and the
// changelog come from the app's own files and never drift from a release.
// Astro builds from site/, and bundling moves this file, so go from the working folder.
const repoRoot = resolve(process.cwd(), '..');

const project = readFileSync(resolve(repoRoot, 'app/project.godot'), 'utf8');
export const version = project.match(/^config\/version="([^"]+)"/m)?.[1] ?? '';

export const changelog = readFileSync(resolve(repoRoot, 'CHANGELOG.md'), 'utf8');

export const repo = 'https://github.com/spicybackend/uchii';
// Names without the version, so these always point at the newest release.
export const files = {
  linux: 'uchii-linux-x86_64.tar.gz',
  windows: 'uchii-windows-x86_64.zip',
};
export const downloads = {
  linux: `${repo}/releases/latest/download/${files.linux}`,
  windows: `${repo}/releases/latest/download/${files.windows}`,
  release: `${repo}/releases/latest`,
};
export const releases = `${repo}/releases`;
/** The GitHub page of one release; tags are `v` and the version. */
export const releaseTag = (v: string) => `${releases}/tag/v${v}`;
export const issues = `${repo}/issues`;
export const licence = `${repo}/blob/main/LICENSE`;

// The download goes to a file first, so a broken or cut-off download stops
// everything before tar unpacks it or the installer runs.
export const installCommand = [
  'mkdir -p ~/Downloads/uchii',
  `curl -fL -o ~/Downloads/uchii.tar.gz ${downloads.linux} \\`,
  '  && tar xzf ~/Downloads/uchii.tar.gz -C ~/Downloads/uchii --strip-components=1 \\',
  '  && ~/Downloads/uchii/install.sh',
].join('\n');
