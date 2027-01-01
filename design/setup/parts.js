// What the drawings of the first setup share, on top of ui.js.
const { T, I, B, glyph, toggle, ring, badge, shadow } = U;
const INK = "#2B1710";
const at = (x, y, w, h, more) => Object.assign({ x, y, width: w, height: h }, more || {});
const wrap = (w) => ({ textGrowth: "fixed-width", width: w, lineHeight: 1.35 });
const FOCUS = { fill: "$well", stroke: "$line", strokeWidth: 4, strokeAlignment: "inner" };
const sign = (p, icon, size, fill) => icon === "steam-logo"
  ? Insert(p, { type: "path", name: "Steam sign", width: size, height: size, viewBox: [0, 0, 256, 256], geometry: STEAM, fill: fill || "$text" })
  : I(p, icon, size, fill);

// A row as on the settings page. `end`: "go" opens something, "turn" changes with left and right.
const line = (p, o) => {
  const r = B(p, "Row " + o.text, Object.assign({ width: "fill_container", height: o.tall || (o.sub ? 68 : 56), cornerRadius: 22, padding: [0, 18], gap: 14, alignItems: "center" }, o.on ? FOCUS : {}));
  if (o.kind) badge(r, o.kind, 28); else if (o.icon) sign(r, o.icon, 28, o.dim ? "$muted" : "$text");
  const w = B(r, "Words " + o.text, { layout: "vertical", width: "fill_container" });
  T(w, o.text, 20, 800, o.dim ? "$muted" : "$text");
  if (o.sub) T(w, o.sub, 16, 700, "$muted");
  if (o.value && o.end !== "turn") T(r, o.value, 18, 700, "$muted");
  if (o.need) U.dot(r, o.need);
  if (o.tick !== undefined) I(r, o.tick ? "check-square" : "square", 30, o.tick ? "$line" : "$muted");
  if (o.toggle !== undefined) toggle(r, o.toggle);
  if (o.end === "turn") { const v = B(r, "Choice " + o.text, { gap: 10, alignItems: "center" }); I(v, "caret-left", 18, o.on ? "$text" : "$muted"); T(v, o.value, 18, 800); I(v, "caret-right", 18, o.on ? "$text" : "$muted"); }
  if (o.end === "go") I(r, "caret-right", 18, "$muted");
  return r;
};
const head = (p, text) => T(B(p, "Heading " + text, { padding: [4, 18, 4, 18] }), text, 16, 800, "$muted");
const card = (s, name, x, y, w, h, more) => B(s, name, Object.assign(at(x, y, w, h), { cornerRadius: 34, fill: "$panel", layout: "vertical", gap: 4, padding: [16, 14], effect: shadow }, more || {}));

// The ring has a gap to the button, as it has around a tile.
const button = (p, text, o, more) => {
  const r = B(p, "Button " + text, Object.assign({ padding: 7, cornerRadius: 36, stroke: o.on ? "$line" : undefined, strokeWidth: o.on ? 4 : 0, strokeAlignment: "inner" }, more || {}));
  const b = B(r, "Face " + text, { height: 54, padding: [0, 28], gap: 12, cornerRadius: 27, fill: o.main ? "$accent" : "$well", alignItems: "center", justifyContent: "center" });
  if (o.icon) I(b, o.icon, 24, o.main ? INK : "$text");
  T(b, text, 20, 900, o.main ? INK : "$text");
  return r;
};
const buttons = (s, list, y) => {
  const r = B(s, "Buttons", { x: 54, y: y || 654, width: 1179, height: 68, gap: 8, justifyContent: "end", alignItems: "center" });
  for (const b of list) button(r, b[0], b[1]);
  return r;
};

const hints = (s, left, right) => {
  for (const [list, side] of [[left, "start"], [right, "end"]]) {
    const r = B(s, "Hints " + side, { x: side === "start" ? 36 : 644, y: 738, width: 600, height: 42, gap: 20, justifyContent: side, alignItems: "center", padding: [0, 18] });
    for (const h of list) { const g = B(r, "Hint " + h[1], { gap: 8, alignItems: "center" }); for (const m of [].concat(h[0])) glyph(g, m); T(g, h[1], 17, 800); }
  }
};
const SKIP = [[["Menu"], "Skip setup"]];
const WALK = [[["LB", "RB"], "Step"], ["B", "Back"]];

// The steps at the top: done ones have a tick, the one now is filled.
const steps = (s, all, now) => {
  const r = B(s, "Steps", { x: 540, y: 36, width: 686, height: 40, gap: 6, justifyContent: "end", alignItems: "center" });
  all.forEach((name, i) => {
    const here = i === now;
    const c = B(r, "Step " + name, { height: 36, padding: [0, here ? 16 : 10], gap: 7, cornerRadius: 18, fill: here ? "$panel" : undefined, alignItems: "center" });
    if (i < now) I(c, "check", 17, "$muted");
    else Insert(c, { type: "ellipse", name: "Dot", width: 9, height: 9, fill: here ? "$line" : "$muted", opacity: here ? 1 : 0.5 });
    T(c, name, 16, 800, here ? "$text" : "$muted");
  });
};
const STEPS = ["Games", "Emulators", "Look", "Buttons", "Accounts"];
const title = (s, text, sub) => {
  T(s, text, 34, 900, "$text", { x: 54, y: 76 });
  if (sub) T(s, sub, 19, 700, "$muted", { x: 54, y: 122 });
};

// Not a real code: it leads nowhere.
const qr = (p, size, more) => {
  const n = 29; let seed = 7, d = "";
  const eye = (x, y) => [[0, 0], [n - 7, 0], [0, n - 7]].some(([a, b]) => x >= a - 1 && x < a + 8 && y >= b - 1 && y < b + 8);
  for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) { seed = (seed * 1103515245 + 12345) % 2147483648; if (!eye(x, y) && seed / 2147483648 > 0.52) d += `M${x} ${y}h1v1h-1z`; }
  for (const [a, b] of [[0, 0], [n - 7, 0], [0, n - 7]]) d += `M${a} ${b}h7v7h-7zM${a + 1} ${b + 1}v5h5v-5zM${a + 2} ${b + 2}h3v3h-3z`;
  const f = B(p, "Code to scan", Object.assign({ width: size, height: size, padding: size * 0.07, cornerRadius: 24, fill: "#FFFDFB" }, more || {}));
  Insert(f, { type: "path", name: "Code", width: "fill_container", height: "fill_container", viewBox: [0, 0, n, n], geometry: d, fill: "#2B2024" });
  return f;
};

const ACCENTS = [["#0AA5DE", "#4CCBF5"], ["#FFB21A", "#FFC44D"], ["#A3D62F", "#B9E457"], ["#F2683C", "#FF8A5C"], ["#DC3F4D", "#FF7580"], ["#E0559A", "#FF8CC3"], ["#8A5CD6", "#B894FF"]];
const accents = (p, dark, size) => {
  const r = B(p, "Accent colours", { gap: 8, padding: [2, 14], alignItems: "center" });
  ACCENTS.forEach((c, i) => {
    const o = B(r, "Accent " + i, { width: size + 12, height: size + 12, cornerRadius: size, justifyContent: "center", alignItems: "center", stroke: i ? undefined : "$line", strokeWidth: i ? 0 : 3, strokeAlignment: "inner" });
    Insert(o, { type: "ellipse", name: "Colour", width: size, height: size, fill: c[dark ? 1 : 0] });
  });
};
// Light, dark or by time, as three small home screens.
// `wide`: of one picture.
const modes = (p, chosen, on, wide) => {
  const r = B(p, "Light and dark", { gap: 8, width: "fill_container", padding: [0, 10] });
  for (const [id, name] of [["auto", "By time"], ["light", "Light"], ["dark", "Dark"]]) {
    const here = id === chosen;
    const c = B(r, "Mode " + name, Object.assign({ width: "fill_container", layout: "vertical", gap: 6, padding: 9, cornerRadius: 22, alignItems: "center" }, here ? { fill: "$well" } : {}, here && on ? { stroke: "$line", strokeWidth: 4, strokeAlignment: "inner" } : {}));
    const shot = B(c, "Picture " + name, { width: "fill_container", height: 72, cornerRadius: 14, layout: "none", clip: true });
    const step = (wide - 16 + 5) / 4;
    const pics = id === "auto" ? [[0, wide / 2, "light"], [wide / 2, wide / 2, "dark"]] : [[0, wide, id]];
    for (const [x, w, kind] of pics) {
      const dark = kind === "dark";
      B(shot, "Ground " + kind, at(x, 0, w, 72, { fill: dark ? "#1D1A20" : "#F6EFE9" }));
      B(shot, "Banner " + kind, at(x + (x ? 0 : 8), 8, w - (w === wide ? 16 : 8), 30, { cornerRadius: w === wide ? 7 : x ? [0, 7, 7, 0] : [7, 0, 0, 7], fill: dark ? "#4CCBF5" : "#0AA5DE" }));
      for (let i = 0; i < (w === wide ? 4 : 2); i++) B(shot, "Tile " + kind, at(x + (x ? 2.5 : 8) + i * step, 45, step - 5, 20, { cornerRadius: 5, fill: dark ? "#3B3540" : "#FFFDFB" }));
    }
    const t = B(c, "Name " + name, { gap: 6, alignItems: "center" });
    if (here) I(t, "check-circle", 18); T(t, name, 16, 800);
  }
};
const COVERS = ["ollie-outlaws", "fuse-fox", "pivot-pup", "mudlark-acres", "rattlecap-racers", "foldborough", "helix-siege", "kickdrum-kid", "tengu-fist", "crown-of-nine-skies"];
const covers = (s, y, size) => COVERS.forEach((c, i) => B(s, "Cover " + c, at(54 + i * (size + 13), y, size, size, { cornerRadius: 20, fill: [{ type: "image", url: `../demo/${c}-square.jpg`, mode: "cover" }] })));

// The four buttons on the right of a controller, the two that can mean yes in colour.
const face = (s, x, y) => {
  const d = B(s, "Face buttons", at(x, y, 330, 330, { layout: "none" }));
  const one = (mark, cx, cy, on) => {
    if (on) Insert(d, { type: "ellipse", name: "Ring " + mark, x: cx - 60, y: cy - 60, width: 120, height: 120, stroke: "$line", strokeWidth: 5, strokeAlignment: "inner" });
    const b = B(d, "Button " + mark, { x: cx - 48, y: cy - 48, width: 96, height: 96, cornerRadius: 48, fill: on ? "$text" : "$well", justifyContent: "center", alignItems: "center" });
    T(b, mark, 42, 900, on ? "$bg" : "$muted");
  };
  one("Y", 165, 62); one("X", 62, 165); one("B", 268, 165, true); one("A", 165, 268, true);
};
const dim = (s) => B(s, "Dim", at(0, 0, 1280, 800, { fill: "#2B202473" }));
return { T, I, B, at, wrap, line, head, card, button, buttons, hints, SKIP, WALK, steps, STEPS, title, qr, accents, modes, covers, face, dim, sign, glyph, ring, badge, toggle, shadow, FOCUS, INK };
