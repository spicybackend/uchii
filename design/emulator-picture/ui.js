const F = "Nunito";
const T = (p, content, size, weight, fill, more) => Insert(p, Object.assign({ type: "text", name: "Text " + String(content).slice(0, 24), fontFamily: F, fontSize: size, fontWeight: String(weight || 800), fill: fill || "$text", content: String(content) }, more || {}));
const I = (p, icon, size, fill, more) => Insert(p, Object.assign({ type: "icon", name: "Icon " + icon, library: "phosphor", icon: icon, width: size, height: size, fill: fill || "$text" }, more || {}));
const B = (p, name, more) => Insert(p, Object.assign({ type: "frame", name: name }, more || {}));
const screen = (page, name, x, y, dark, back) => B(page, name, { x, y, width: 1280, height: 800, layout: "none", clip: true, theme: { mode: dark ? "dark" : "light" }, fill: back ? [{ type: "image", url: back, mode: "cover" }] : "$bg" });
const glyph = (p, mark, fill, ink) => {
  const round = mark.length < 2 || mark.startsWith("@");
  const g = B(p, "Glyph " + mark, { height: 26, width: round ? 26 : "fit_content", padding: round ? 0 : [0, 9], cornerRadius: round ? 13 : 9, fill: fill || "$text", justifyContent: "center", alignItems: "center" });
  if (mark.startsWith("@")) I(g, mark.slice(1), 15, ink || "$bg"); else T(g, mark, 14, 900, ink || "$bg");
  return g;
};
const hints = (s, list) => {
  const r = B(s, "Hints", { layoutPosition: "absolute", x: 0, y: 738, width: 1280, height: 42, padding: [0, 36], gap: 20, justifyContent: "end", alignItems: "center" });
  for (const h of list) { const g = B(r, "Hint " + h[1], { gap: 8, alignItems: "center" }); for (const m of [].concat(h[0])) glyph(g, m); T(g, h[1], 17, 800); }
  return r;
};
const row = (p, o) => {
  const r = B(p, "Row " + o.text, { width: "fill_container", height: o.tall || 58, cornerRadius: 22, padding: [0, 20, 0, 18], gap: 14, alignItems: "center", fill: o.on ? "$well" : undefined, stroke: o.on ? "$line" : undefined, strokeWidth: o.on ? 4 : 0, strokeAlignment: "inner" });
  if (o.icon === "steam-logo") Insert(r, { type: "path", name: "Steam sign", width: 28, height: 28, viewBox: [0, 0, 256, 256], geometry: "M128,20A108,108,0,1,0,236,128,108.12,108.12,0,0,0,128,20Zm50.16,122.22a40,40,0,1,0-57.25-55.34L92.57,123.6,55.18,86.21a83.55,83.55,0,1,1-9.39,24.55l32.76,32.76a32,32,0,0,0,49.51,37.41ZM117,131.27A40.26,40.26,0,0,0,132.73,147L113.3,162l-.25.2a7.93,7.93,0,0,1-5,1.79,8,8,0,0,1-8-8,7.93,7.93,0,0,1,1.79-5.05l.2-.25ZM152,128a16,16,0,1,1,16-16A16,16,0,0,1,152,128Z", fill: "$text" });
  else if (o.icon) I(r, o.icon, o.iconSize || 28, o.iconFill);
  const w = B(r, "Words " + o.text, { layout: "vertical", width: "fill_container" });
  T(w, o.text, o.size || 21, 800, o.fill);
  if (o.sub) T(w, o.sub, 16, 700, o.subFill || "$muted");
  if (o.toggle !== undefined) toggle(r, o.toggle);
  if (o.value) T(r, o.value, 19, 700, o.valueFill || "$muted");
  if (o.badge) dot(r, o.badge);
  if (o.more) I(r, "caret-right", 18, "$muted"); else if (o.value) I(r, "caret-down", 18, "$muted");
  return r;
};
const toggle = (p, on) => {
  const t = B(p, "Switch " + (on ? "on" : "off"), { width: 52, height: 30, cornerRadius: 15, padding: 4, justifyContent: on ? "end" : "start", fill: on ? "$accent" : "$well", stroke: on ? undefined : "$muted", strokeWidth: on ? 0 : 2, strokeAlignment: "inner", alignItems: "center" });
  Insert(t, { type: "ellipse", name: "Knob", width: on ? 22 : 18, height: on ? 22 : 18, fill: on ? "#FFFDFB" : "$muted" });
  return t;
};
const dot = (p, text) => { const d = B(p, "Badge " + text, { height: 26, padding: [0, 10], cornerRadius: 13, fill: "$amber", alignItems: "center", justifyContent: "center" }); T(d, text, 15, 900, "#2B2024"); return d; };
const ring = (p, size, part, more) => {
  const r = B(p, "Progress " + Math.round(part * 100), Object.assign({ width: size, height: size, layout: "none" }, more || {}));
  Insert(r, { type: "ellipse", name: "Track", x: 0, y: 0, width: size, height: size, innerRadius: 0.72, fill: "$well" });
  Insert(r, { type: "ellipse", name: "Part", x: 0, y: 0, width: size, height: size, innerRadius: 0.72, fill: "$accent", startAngle: 90, sweepAngle: -360 * part });
  return r;
};
const badge = (p, kind, size) => { const b = B(p, "Sign " + kind, { width: size, height: size, cornerRadius: size / 2, fill: kind === "good" ? "$green" : kind === "bad" ? "$amber" : "$well", justifyContent: "center", alignItems: "center" }); I(b, kind === "good" ? "check" : kind === "bad" ? "warning" : kind === "stopped" ? "x" : kind, size * 0.6, kind === "good" || kind === "bad" ? "#2B2024" : "$text"); return b; };
const shadow = { type: "shadow", offset: { x: 0, y: 4 }, blur: 24, color: "$shadow" };
const pill = (p, o, more) => {
  const some = o.mark || o.part !== undefined;
  const r = B(p, "Status pill", Object.assign({ height: 46, padding: [0, 16, 0, some ? 11 : 16], gap: 11, cornerRadius: 23, fill: "$panel", alignItems: "center" }, more || {}));
  if (o.part !== undefined) ring(r, 26, o.part);
  else if (o.mark === "dot") { const d = B(r, "Dot", { width: 26, height: 26, justifyContent: "center", alignItems: "center" }); Insert(d, { type: "ellipse", name: "Amber dot", width: 12, height: 12, fill: "$amber" }); }
  else if (o.mark) badge(r, o.mark, 26);
  if (o.text) T(r, o.text, 18, 800);
  if (o.more) T(r, o.more, 18, 700, "$muted");
  if (some) Insert(r, { type: "rectangle", name: "Line", width: 2, height: 24, fill: "$well" });
  T(r, o.time || "11:37 am", 18, 800);
  const b = B(r, "Battery", { gap: 6, alignItems: "center" });
  I(b, "battery-high", 26); T(b, "96%", 17, 800);
  return r;
};
const GROUPS = [["palette", "Look"], ["house-simple", "Home screen"], ["storefront", "Games and accounts"], ["disc", "Emulated games"], ["game-controller", "Controls"], ["bell", "Sounds and messages"], ["hard-drives", "Storage"], ["question", "Help and about"]];
const panes = (s, at, o) => {
  T(s, "Settings", 30, 900, null, { x: 54, y: 38 });
  const left = B(s, "Groups", { x: 36, y: 96, width: 304, layout: "vertical", gap: 6 });
  GROUPS.forEach((g, i) => {
    const here = i === at;
    const r = B(left, "Group " + g[1], { width: "fill_container", height: 62, cornerRadius: 22, padding: [0, 14, 0, 18], gap: 12, alignItems: "center", fill: here ? "$panel" : undefined });
    if (here) Insert(r, { type: "rectangle", name: "Here", layoutPosition: "absolute", x: 6, y: 20, width: 5, height: 22, cornerRadius: 3, fill: "$accent" });
    I(r, g[0], 28, here ? "$text" : "$muted");
    const w = B(r, "Words " + g[1], { width: "fill_container" });
    T(w, g[1], 19, 800, here ? "$text" : "$muted");
    if (o.badges && o.badges[i]) dot(r, o.badges[i]);
  });
  T(s, GROUPS[at][1], 26, 900, null, { x: 386, y: 41 });
  const bar = B(s, "Top right", { x: 700, y: 34, width: 544, height: 46, justifyContent: "end" });
  pill(bar, o.pill || {});
  const card = B(s, "Right pane", { x: 364, y: 96, width: 880, height: 626, cornerRadius: 40, fill: "$panel", layout: "vertical", padding: [22, 22, 0, 22], effect: shadow });
  const list = B(card, "Rows", { layout: "vertical", gap: 4, width: "fill_container", height: "fill_container" });
  Insert(card, { type: "rectangle", name: "Line", width: "fill_container", height: 2, fill: "$well" });
  const foot = B(card, "Explanation", { width: "fill_container", height: 78, padding: [0, 18], gap: 12, alignItems: "center" });
  I(foot, "info", 24, "$muted");
  T(foot, o.says || "", 17, 700, "$muted", { textGrowth: "fixed-width", width: "fill_container", lineHeight: 1.35 });
  return list;
};
const head = (p, text, first) => { const h = B(p, "Heading " + text, { padding: [first ? 2 : 12, 18, 4, 18] }); T(h, text, 16, 800, "$muted"); return h; };
const turn = (p, o) => {
  const r = row(p, Object.assign({}, o, { value: undefined }));
  const v = B(r, "Choice", { gap: 10, alignItems: "center" });
  if (o.on) I(v, "caret-left", 18, "$text");
  T(v, o.value, 19, 700, o.on ? "$text" : "$muted");
  if (o.on) I(v, "caret-right", 18, "$text");
  return r;
};
const device = (p, x, y, lit) => {
  const d = B(p, "Legion Go drawing", { x, y, width: 580, height: 270, layout: "none" });
  const body = { fill: "$well", stroke: "$muted", strokeWidth: 3, strokeAlignment: "inner" };
  const soft = { fill: "$bg", stroke: "$muted", strokeWidth: 2, strokeAlignment: "inner" };
  B(d, "Tablet", Object.assign({ x: 92, y: 10, width: 396, height: 246, cornerRadius: 10 }, body));
  B(d, "Screen", { x: 108, y: 24, width: 364, height: 218, cornerRadius: 8, fill: "$bg" });
  B(d, "Left controller", Object.assign({ x: 0, y: 0, width: 96, height: 270, cornerRadius: [46, 8, 12, 54] }, body));
  B(d, "Right controller", Object.assign({ x: 484, y: 0, width: 96, height: 270, cornerRadius: [8, 46, 54, 12] }, body));
  const round = (n, cx, cy, w) => Insert(d, Object.assign({ type: "ellipse", name: n, x: cx - w / 2, y: cy - w / 2, width: w, height: w }, soft));
  round("Left stick", 34, 66, 42);
  Insert(d, Object.assign({ type: "path", name: "D-pad", x: 38, y: 90, width: 48, height: 48, viewBox: [0, 0, 48, 48], geometry: "M16 4 Q16 0 20 0 H28 Q32 0 32 4 V16 H44 Q48 16 48 20 V28 Q48 32 44 32 H32 V44 Q32 48 28 48 H20 Q16 48 16 44 V32 H4 Q0 32 0 28 V20 Q0 16 4 16 H16 Z" }, soft));
  for (const c of [[542, 44], [524, 62], [560, 62], [542, 80]]) round("Face button", c[0], c[1], 17);
  round("Right stick", 513, 118, 42);
  B(d, "Touchpad", Object.assign({ x: 492, y: 150, width: 58, height: 56, cornerRadius: 10 }, soft));
  const key = (id, kx, ky, w, h) => {
    const on = lit && lit.includes(id);
    B(d, "Button " + id, { x: kx, y: ky, width: w, height: h, cornerRadius: h / 2, fill: on ? "$accent" : "$panel", stroke: "$line", strokeWidth: 3, strokeAlignment: "inner", effect: on ? { type: "shadow", offset: { x: 0, y: 0 }, blur: 18, color: "$line" } : undefined });
  };
  key("left", 58, 17, 28, 16); key("menu", 50, 164, 30, 14); key("view", 50, 196, 30, 14); key("right", 494, 17, 28, 16);
  return d;
};
const buttonsPage = (page, name, x, y, dark, o) => {
  const s = screen(page, name, x, y, dark);
  T(s, "Buttons on your Legion Go", 30, 900, null, { x: 54, y: 38 });
  const bar = B(s, "Top right", { x: 700, y: 34, width: 544, height: 46, justifyContent: "end" });
  pill(bar, {});
  const does = o.swapped ? { left: ["Quick settings", "The game's View"], menu: ["Quick settings", "Quick settings"], view: ["Uchii's menu", "Steam's menu"], right: ["Uchii's menu", "The game's Menu"] } : { left: ["Uchii's menu", "Steam's menu"], menu: ["Uchii's menu", "The game's Menu"], view: ["Quick settings", "The game's View"], right: ["Quick settings", "Quick settings"] };
  const names = { left: ["Left Legion"], menu: ["Menu", "@list"], view: ["View", "@copy"], right: ["Right Legion"] };
  const lit = o.lit || [];
  const line = (id, lx, ly, w, h, g) => Insert(s, { type: "path", name: "Line to " + id, x: lx, y: ly, width: w, height: h, viewBox: [0, 0, w, h], geometry: g, stroke: lit.includes(id) ? "$line" : "$muted", strokeWidth: lit.includes(id) ? 5 : 3, strokeLinecap: "round", strokeLinejoin: "round" });
  device(s, 350, 112, lit);
  line("left", 306, 136, 100, 2, "M0 1 H100"); line("menu", 306, 282, 92, 2, "M0 1 H92"); line("view", 306, 315, 92, 45, "M0 45 H22 V0 H92"); line("right", 874, 136, 100, 2, "M0 1 H100");
  const card = (id, cx, cy) => {
    const on = lit.includes(id);
    const c = B(s, "What " + id + " does", { x: cx, y: cy, width: 270, height: 106, cornerRadius: 22, fill: on ? "#BFE6F6" : "$panel", layout: "vertical", gap: 3, padding: [11, 16] });
    const t = B(c, "Title " + id, { gap: 8, alignItems: "center", height: 28 });
    if (names[id][1]) glyph(t, names[id][1]);
    T(t, names[id][0], 19, 900);
    [["In Uchii", 0], ["In games", 1]].forEach((k) => { const r = B(c, k[0] + " " + id, { width: "fill_container", gap: 8, alignItems: "center", height: 24 }); const b = B(r, "Label", { width: 70 }); T(b, k[0], 15, 700, "$muted"); T(r, does[id][k[1]], 17, 800); });
  };
  card("left", 36, 100); card("menu", 36, 216); card("view", 36, 332); card("right", 974, 100);
  const tip = B(s, "Tip", { x: 350, y: 398, width: 580, layout: "vertical", alignItems: "center" });
  T(tip, o.tip || "Press one of the four, and it lights up.", 18, 800, o.tip ? "$text" : "$muted");
  if (o.note) { const n = B(s, "Preview note", { x: 460, y: 208, width: 360, height: 76, layout: "vertical", gap: 2, justifyContent: "center", alignItems: "center" }); T(n, o.note[0], 22, 900); T(n, o.note[1], 17, 700, "$muted"); }
  const way = (cy, title, text, used, on) => {
    const c = B(s, "Layout " + title, { x: 36, y: cy, width: 596, height: 128, cornerRadius: 30, fill: on ? "$well" : "$panel", padding: [0, 24], gap: 18, alignItems: "center", stroke: on ? "$line" : undefined, strokeWidth: on ? 4 : 0, strokeAlignment: "inner" });
    I(c, used ? "check-circle" : "circle", 30);
    const w = B(c, "Words " + title, { layout: "vertical", gap: 2, width: "fill_container" });
    const t = B(w, "Line " + title, { gap: 12, alignItems: "center" });
    T(t, title, 22, 900);
    if (used) { const u = B(t, "In use", { height: 26, padding: [0, 11], cornerRadius: 13, fill: "$green", alignItems: "center" }); T(u, "In use", 15, 900, "#2B2024"); }
    T(w, text[0], 17, 700, "$muted"); T(w, text[1], 17, 700, "$muted");
  };
  way(456, "As built", ["In games, the Legion buttons open Steam and Uchii.", "View and Menu are the game's."], !o.saved, o.at === "built");
  way(594, "Swapped", ["In games, View and Menu open Steam and Uchii.", "The Legion buttons are the game's View and Menu."], o.saved, o.at === "swapped");
  const more = B(s, "More", { x: 648, y: 456, width: 596, height: 266, cornerRadius: 30, fill: "$panel", layout: "vertical", gap: 4, padding: [18, 16] });
  head(more, "What they open", true);
  row(more, { icon: "house-simple", text: "In Uchii", value: "Uchii's menus" });
  row(more, { icon: "sliders-horizontal", text: "Quick settings in games", value: "Uchii's" });
  row(more, { icon: "arrow-counter-clockwise", text: "Reset these buttons" });
  hints(s, [["B", "Back"]].concat(o.does === "" ? [] : [["A", o.does || "Use this"]]));
  return s;
};
return { buttonsPage, pill, GROUPS, panes, head, turn, device, T, I, B, screen, glyph, hints, row, toggle, dot, ring, badge, shadow };
