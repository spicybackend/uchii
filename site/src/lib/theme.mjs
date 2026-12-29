// Light or dark. The dark styles stay in the code, but for now the site always
// shows the light one, whatever the reader's device is set to. Set darkMode to
// true to let the site follow the device again.
export const darkMode = false;

/**
 * A PostCSS step that drops every `@media (prefers-color-scheme: dark)` block
 * from the built CSS, in global sheets and component styles alike, while
 * darkMode is off. The source keeps them, so turning dark back on is one line.
 */
export function lightOnly() {
  return {
    postcssPlugin: 'uchii-light-only',
    AtRule: {
      media(rule) {
        if (/prefers-color-scheme:\s*dark/.test(rule.params)) rule.remove();
      },
    },
  };
}
lightOnly.postcss = true;
