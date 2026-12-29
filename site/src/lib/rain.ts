// Rain: the faint slanted streaks on the blue panels, as in the design's rain
// script. A fixed seed keeps every build the same, so pages don't change by themselves.

export type RainOptions = {
  width: number;
  height: number;
  count: number;
  seed: number;
  /** Degrees from flat; the streaks lean like "/". */
  angle?: number;
  thick?: number;
  /** An ellipse (centre and radii, in the same units) the streaks stay out of. */
  avoid?: { cx: number; cy: number; rx: number; ry: number };
};

function random(seed: number) {
  let s = seed >>> 0;
  return () => {
    // mulberry32: tiny, and good enough for scattering streaks.
    s = (s + 0x6d2b79f5) >>> 0;
    let t = s;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

/** SVG markup with one rounded line per streak, coloured by `currentColor`. */
export function rain({ width, height, count, seed, angle = 62, thick = 12, avoid }: RainOptions): string {
  const next = random(seed);
  const a = (angle * Math.PI) / 180;
  const lines: string[] = [];
  let tries = 0;
  while (lines.length < count && tries < count * 40) {
    tries++;
    const length = 50 + next() * 130;
    const t = thick * (0.6 + next() * 0.6);
    const cx = -60 + next() * (width + 120);
    const cy = -60 + next() * (height + 120);
    const dx = (Math.cos(a) * length) / 2;
    const dy = (Math.sin(a) * length) / 2;
    if (avoid) {
      // Keep the whole streak, not just its middle, out of the quiet area.
      const inside = [-1, 0, 1].some((k) => {
        const x = (cx + k * dx - avoid.cx) / avoid.rx;
        const y = (cy - k * dy - avoid.cy) / avoid.ry;
        return x * x + y * y < 1;
      });
      if (inside) continue;
    }
    const f = (n: number) => n.toFixed(1);
    lines.push(
      `<line x1="${f(cx - dx)}" y1="${f(cy + dy)}" x2="${f(cx + dx)}" y2="${f(cy - dy)}" stroke-width="${f(t)}"/>`,
    );
  }
  return `<svg class="rain" viewBox="0 0 ${width} ${height}" preserveAspectRatio="xMidYMid slice" aria-hidden="true" focusable="false"><g stroke="currentColor" stroke-linecap="round">${lines.join('')}</g></svg>`;
}
