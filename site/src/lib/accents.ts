// The app's seven accent colours. Icons and pills sit on their soft versions
// (`--<accent>-soft` in global.css), so the whole site shares one family of hues.
export type Accent = 'pool' | 'amber' | 'lime' | 'orange' | 'red' | 'pink' | 'purple';

/** The soft background for an accent, as a CSS value. */
export const soft = (accent: Accent): string => `var(--${accent}-soft)`;
