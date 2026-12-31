// Display page of the quick settings. Sizes are those of quick_panel.gd and layer.gd at 1280x800.
const backdrop = (p, art, x0, x1) => {
  const w = x1 - x0;
  Insert(p, { type: "rectangle", name: "Game", x: 1280, y: 0, width: 1280, height: 800, flipX: true, fill: [{ type: "image", url: "../demo/" + art + ".jpg", mode: "cover", transform: [1 / w, 0, 0, 1, -x0 / w, 0] }] });
  Insert(p, { type: "rectangle", name: "Dimmed", x: 0, y: 0, width: 1280, height: 800, fill: "#00000059" });
};
const frame = (page, name, x, y, art, dark, crop) => {
  const s = B(page, name, { x, y, width: 1280, height: 800, layout: "none", clip: true, theme: { mode: dark ? "dark" : "light" }, fill: "#1D1A20" });
  backdrop(s, art, crop ? crop[0] : 0.46, crop ? crop[1] : 0.98);
  return s;
};
const foot = (s, list) => {
  const r = B(s, "Hints", { x: 0, y: 738, width: 1280, height: 42, padding: [0, 36], gap: 22, justifyContent: "end", alignItems: "center" });
  for (const h of list) { const g = B(r, "Hint " + h[1], { gap: 8, alignItems: "center" }); for (const m of [].concat(h[0])) glyph(g, m, "#FFFDFB", "#3B2F33"); T(g, h[1], 17, 800, "#FFFDFB"); }
};
const card = (s, title, right, back) => {
  const c = B(s, "Panel", { x: 776, y: 24, width: 480, height: 692, cornerRadius: 40, fill: "$panel", layout: "vertical", gap: 8, padding: 26, effect: shadow });
  const h = B(c, "Head", { width: "fill_container", height: 48, gap: 10, alignItems: "center" });
  if (back) I(h, "caret-left", 24, "$muted");
  const t = B(h, "Title", { width: "fill_container" }); T(t, title, 28, 900);
  if (right) T(h, right, 20, 800, "$muted");
  return c;
};
const line = (c) => { const m = B(c, "Divider", { width: "fill_container", padding: [6, 18] }); Insert(m, { type: "rectangle", name: "Line", width: "fill_container", height: 2, fill: "$well" }); };
const bar = (c, icon, text, part, tall, on) => {
  const r = B(c, "Row " + text, { width: "fill_container", height: tall, cornerRadius: 22, padding: [0, 20, 0, 18], gap: 14, alignItems: "center", fill: on ? "$well" : undefined, stroke: on ? "$line" : undefined, strokeWidth: on ? 4 : 0, strokeAlignment: "inner" });
  I(r, icon, 28); const w = B(r, "Words " + text, { width: "fill_container" }); T(w, text, 20, 800);
  const b = B(r, "Slider", { width: 190, height: 14, cornerRadius: 7, fill: "$well", layout: "none" });
  Insert(b, { type: "rectangle", name: "Part", x: 0, y: 0, width: 190 * part, height: 14, cornerRadius: 7, fill: "$accent" });
};
// o: icon, text, value, on (chosen now), kind: "turn" | "go" | "act", later (from the next start), mark (a small word)
const line1 = (c, o, tall) => {
  const r = B(c, "Row " + o.text, { width: "fill_container", height: tall, cornerRadius: 22, padding: [0, 20, 0, 18], gap: 14, alignItems: "center", fill: o.on ? "$well" : undefined, stroke: o.on ? "$line" : undefined, strokeWidth: o.on ? 4 : 0, strokeAlignment: "inner" });
  I(r, o.icon, 28);
  const w = B(r, "Words " + o.text, { width: "fill_container", gap: 10, alignItems: "center" });
  T(w, o.text, 20, 800);
  if (o.value) {
    const v = B(r, "Value " + o.text, { gap: 8, alignItems: "center" });
    if (o.kind === "turn") I(v, "caret-left", 16, o.on ? "$text" : "$muted");
    T(v, o.value, 19, 700, o.on ? "$text" : "$muted");
    if (o.kind === "turn") I(v, "caret-right", 16, o.on ? "$text" : "$muted");
  }
  if (o.kind === "go") I(r, "caret-right", 18, "$muted");
};
const part = (c, text) => { const h = B(c, "Part " + text, { padding: [2, 18, 0, 18] }); T(h, text, 15, 800, "$muted"); };
const says = (c, text) => {
  B(c, "Room", { width: "fill_container", height: "fill_container" });
  const f = B(c, "Explanation", { width: "fill_container", padding: [0, 18, 2, 18], gap: 10, alignItems: "center" });
  I(f, "info", 22, "$muted"); T(f, text, 15, 700, "$muted", { textGrowth: "fixed-width", width: "fill_container", lineHeight: 1.35 });
};
const page = (p, name, x, y, o) => {
  const s = frame(p, name, x, y, o.art, o.dark, o.crop);
  const c = card(s, "Display", o.emulator, true);
  const tall = o.tall || 52;
  if (o.now.length) { o.now.forEach((r) => line1(c, r, tall)); }
  if (o.later && o.later.length) { if (o.now.length) line(c); part(c, "From the next start"); o.later.forEach((r) => line1(c, r, tall)); }
  if (o.end && o.end.length) { line(c); o.end.forEach((r) => line1(c, r, tall)); }
  says(c, o.says);
  foot(s, o.hints || [["B", "Back"], [["@caret-left", "@caret-right"], "Change"]]);
  return s;
};
return { page, frame, card, line, bar, line1, part, says, foot };
