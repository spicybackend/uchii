const F = "Nunito";
const B = (p, name, more) => Insert(p, Object.assign({ type: "frame", name }, more || {}));
const T = (p, content, size, weight, fill, more) => Insert(p, Object.assign({ type: "text", name: "Text " + String(content).slice(0, 24), fontFamily: F, fontSize: size, fontWeight: String(weight || 800), fill: fill || "$text", content: String(content) }, more || {}));
const I = (p, icon, size, fill, more) => Insert(p, Object.assign({ type: "icon", name: "Icon " + icon, library: "phosphor", icon, width: size, height: size, fill: fill || "$text" }, more || {}));
const INK = "#2B2024";
const v = (a, b) => ({ type: "color", value: [{ value: a, theme: { mode: "light" } }, { value: b, theme: { mode: "dark" } }] });
SetVariables({
  bg: v("#F6EFE9", "#1D1A20"), panel: v("#FFFDFB", "#29252D"), well: v("#EADFD6", "#3B3540"), text: v("#3B2F33", "#F7EFEA"),
  muted: v("#75636A", "#B7A9B0"), accent: v("#0AA5DE", "#4CCBF5"), foot: v("#928D8A", "#141217"), shadow: v("#3B1F1426", "#00000059"),
  amber: { type: "color", value: "#F7C98B" }, green: { type: "color", value: "#BFDDB4" }
});

const page = Pages()[0].id;
Get(page, (n, c) => { if (c.depth === 1) { c.skipChildren(); return n.id; } }).forEach((id) => Delete(id));

const ring = (p, size, part, track) => {
  const r = B(p, "Progress ring", { width: size, height: size, layout: "none" });
  Insert(r, { type: "ellipse", name: "Track", x: 0, y: 0, width: size, height: size, innerRadius: 0.72, fill: track || "$well" });
  Insert(r, { type: "ellipse", name: "Part", x: 0, y: 0, width: size, height: size, innerRadius: 0.72, fill: "$accent", startAngle: 90, sweepAngle: -360 * (part < 0 ? 0.28 : part) });
};
const bar = (p, wide, part, tall, track) => {
  const b = B(p, "Bar", { width: wide, height: tall, cornerRadius: tall / 2, fill: track || "$well", layout: "none" });
  B(b, "Part of it", { x: 0, y: 0, width: Math.max(tall, Math.round(wide * part)), height: tall, cornerRadius: tall / 2, fill: "$accent" });
};
const badge = (p, kind, size) => {
  const b = B(p, "Sign " + kind, { width: size, height: size, cornerRadius: size / 2, fill: kind === "good" ? "$green" : "$amber", justifyContent: "center", alignItems: "center" });
  I(b, kind === "good" ? "check" : "warning", size * 0.6, INK);
};
const glyph = (p, mark) => { const g = B(p, "Button " + mark, { width: 26, height: 26, cornerRadius: 13, fill: "$text", justifyContent: "center", alignItems: "center" }); T(g, mark, 14, 900, "$bg"); };
const pill = (p, o) => {
  const r = B(p, "Status pill", { height: 46, padding: [0, 16, 0, 11], gap: 11, cornerRadius: 23, fill: "$panel", alignItems: "center" });
  if (o.kind) badge(r, o.kind, 26); else ring(r, 26, o.part);
  T(r, o.text, 18, 800);
  if (o.more) T(r, o.more, 18, 700, "$muted");
  Insert(r, { type: "rectangle", name: "Line", width: 2, height: 20, fill: "$well" });
  T(r, "10:30", 18, 800);
  const b = B(r, "Battery", { gap: 6, alignItems: "center" });
  I(b, "battery-high", 26); T(b, "82%", 17, 800);
};
const head = (p, text, above) => { const h = B(p, "Heading " + text, { padding: [above, 18, 0, 18] }); T(h, text, 17, 800, "$muted"); };
const FOCUS = { fill: "$well", stroke: "$accent", strokeWidth: 4, strokeAlignment: "inner" };

const item = (p, o) => {
  const r = B(p, "Item " + o.title, Object.assign({ width: "fill_container", height: o.tall || 74, cornerRadius: 22, gap: 16, padding: [0, 18], alignItems: "center" }, o.on ? FOCUS : {}));
  if (o.kind) badge(r, o.kind, 32); else if (o.part !== undefined) ring(r, 32, o.part, o.on && "$panel"); else I(B(r, "Sign", { width: 32, height: 32, justifyContent: "center", alignItems: "center" }), o.icon, 26);
  const w = B(r, "Words", { layout: "vertical", width: "fill_container" });
  T(w, o.title, 19, 800);
  if (o.detail) T(w, o.detail, 16, 700, "$muted");
  if (o.does) T(r, o.does, 17, 800, o.on ? "$text" : "$muted");
  if (o.caret) I(r, o.caret, 20, o.on ? "$text" : "$muted");
  return r;
};

const now = { title: "Fuse Fox", detail: "Game Boy Advance, 5.3 MB of 8.4 MB", part: 0.63 };
const all = { title: "Sending 137 games", detail: "48 of 137 sent, 1.9 GB of 5.2 GB", part: 0.37 };

const inside = (p, wide, track) => {
  const top = B(p, "The game now", { layout: "vertical", width: "fill_container", gap: 8 });
  const line = B(top, "Its name", { width: "fill_container", justifyContent: "space_between", alignItems: "center" });
  T(line, now.title, 17, 800); T(line, "63%", 16, 700, "$muted");
  bar(top, wide, now.part, 8, track);
  T(top, now.detail, 16, 700, "$muted");
  return top;
};

const open = (p, at) => {
  const c = B(p, "Batch, open", { layout: "vertical", width: "fill_container", cornerRadius: 22, fill: "$bg", padding: 0 });
  item(c, Object.assign({ on: at === 0, caret: "caret-up" }, all));
  const b = B(c, "Details", { layout: "vertical", width: "fill_container", padding: [12, 18, 14, 66], gap: 14 });
  inside(b, 452, "$well");
  const n = B(b, "After it", { gap: 8, width: "fill_container" });
  T(n, "Next", 16, 800); T(n, "Pivot Pup, then 87 more", 16, 700, "$muted");
  item(c, { icon: "x", title: "Stop sending", detail: "What was sent stays on your server", on: at === 1, tall: 70 });
};

const both = (p) => {
  const r = B(p, "Batch, always open", Object.assign({ layout: "vertical", width: "fill_container", cornerRadius: 22, padding: [14, 18, 16, 18], gap: 12 }, FOCUS));
  const top = B(r, "All of them", { width: "fill_container", gap: 16, alignItems: "center" });
  ring(top, 32, all.part, "$panel");
  const w = B(top, "Words", { layout: "vertical", width: "fill_container" });
  T(w, all.title, 19, 800); T(w, all.detail, 16, 700, "$muted");
  T(top, "Stop", 17, 800);
  inside(B(r, "Below", { layout: "vertical", width: "fill_container", padding: [0, 0, 0, 48] }), 452, "$panel");
};

const activity = (name, x, y, dark, fill, hints) => {
  const s = B(page, name, { x, y, width: 1280, height: 800, layout: "none", clip: true, theme: { mode: dark ? "dark" : "light" }, fill: dark ? "$bg" : [{ type: "image", url: "../menus/now-home.jpg", mode: "cover" }] });
  if (!dark) Insert(s, { type: "rectangle", name: "Dim", x: 0, y: 0, width: 1280, height: 800, fill: "#2B202473" });
  Insert(s, { type: "rectangle", name: "Quiet foot", x: 0, y: 722, width: 1280, height: 78, fill: "$foot" });
  const c = B(s, "Activity panel", { x: 676, y: 24, width: 580, height: 692, cornerRadius: 40, fill: "$panel", layout: "vertical", padding: [28, 22], gap: 4 });
  const h = B(c, "Heading", { height: 44, padding: [0, 18], alignItems: "center" }); T(h, "Activity", 28, 900);
  head(c, "Now", 0);
  fill(c);
  head(c, "Earlier", 12);
  item(c, { kind: "good", title: "155 new games", detail: "Steam, Nintendo 64 and more, 10:03", does: "Show" });
  const foot = B(s, "Hints", { x: 0, y: 738, width: 1280, height: 42, padding: [0, 36], gap: 20, justifyContent: "end", alignItems: "center" });
  for (const k of hints) { const g = B(foot, "Hint " + k[1], { gap: 8, alignItems: "center" }); glyph(g, k[0]); T(g, k[1], 17, 800, dark ? "$text" : INK); }
  return s;
};

const ids = {};
ids["a-closed"] = activity("A1 One line for all", 0, 0, false, (c) => item(c, Object.assign({ on: true, caret: "caret-down" }, all)), [["B", "Close"], ["A", "Details"]]);
ids["a-open"] = activity("A2 Opened", 1360, 0, false, (c) => open(c, 0), [["B", "Close"], ["A", "Hide details"]]);
ids["a-open-dark"] = activity("A2 Opened, dark, on Stop", 2720, 0, true, (c) => open(c, 1), [["B", "Close"], ["A", "Stop"]]);
ids["b-both"] = activity("B Both always", 0, 880, false, both, [["B", "Close"], ["A", "Stop"]]);

const s = B(page, "States", { x: 1360, y: 880, width: 1280, height: 800, fill: "$bg", theme: { mode: "light" }, layout: "vertical", padding: [28, 40], gap: 10 });
T(s, "The same count everywhere", 28, 900);
const cols = B(s, "Titles", { width: "fill_container", gap: 24 });
for (const [text, wide] of [["When", 180], ["Status pill", 490], ["Line in Activity", 482]]) { const h = B(cols, "Title " + text, { width: wide }); T(h, text, 16, 800, "$muted"); }
const STATES = [
  ["Just started", { part: 0.01, text: "Sending 137 games", more: "0 of 137" }, { part: 0.01, title: "Sending 137 games", detail: "0 of 137 sent, 3 MB of 5.2 GB", caret: "caret-down" }],
  ["Under way", { part: 0.37, text: "Sending 137 games", more: "48 of 137" }, Object.assign({ caret: "caret-down" }, all)],
  ["One did not work", { part: 0.52, text: "Sending 137 games", more: "70 of 137" }, { part: 0.52, title: "Sending 137 games", detail: "70 of 137 sent, 1 not sent, 2.7 GB of 5.2 GB", caret: "caret-down" }],
  ["RomM looks for them", { part: -1, text: "Waiting for RomM", more: "" }, { part: -1, title: "Waiting for RomM to find them", detail: "136 of 137 sent, 1 not sent", caret: "caret-down" }],
  ["Done", { kind: "good", text: "136 games are on your server" }, { kind: "good", title: "136 games are on your server", detail: "Sent from this device, 10:30" }],
  ["The one that failed", { kind: "bad", text: "Tengu Fist was not sent" }, { kind: "bad", title: "Tengu Fist was not sent", detail: "Its file could not be read here. 10:30", does: "Try again" }],
  ["Only one game", { part: 0.63, text: "Sending Fuse Fox", more: "63%" }, { part: 0.63, title: "Sending Fuse Fox", detail: "5.3 MB of 8.4 MB, 63%", does: "Stop" }]
];
for (const [when, a, b] of STATES) {
  const r = B(s, "State " + when, { width: "fill_container", height: 84, gap: 24, alignItems: "center" });
  T(B(r, "When " + when, { width: 180 }), when, 18, 800);
  pill(B(r, "Pill " + when, { width: 490 }), a);
  const box = B(r, "Line " + when, { width: 482, height: 82, cornerRadius: 28, fill: "$panel", padding: [4, 6], alignItems: "center" });
  item(box, b);
}
ids.states = s;
return ids;
