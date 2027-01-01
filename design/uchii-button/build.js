// Draws every screen anew. In pen.dev's `execute`:
// new Function("Insert","Pages","Get","Delete","ReadAsset","WriteAsset","Export","SetVariables", ReadAsset("build.js"))(Insert,Pages,Get,Delete,ReadAsset,WriteAsset,Export,SetVariables)
const U = new Function("Insert", ReadAsset("ui.js"))(Insert);
const { T, I, B, glyph, hints, row, head, panes, pill, device, shadow, badge } = U;
const v = (a, b) => ({ type: "color", value: [{ value: a, theme: { mode: "light" } }, { value: b, theme: { mode: "dark" } }] });
SetVariables({
  bg: v("#F6EFE9", "#1D1A20"), panel: v("#FFFDFB", "#29252D"), well: v("#EADFD6", "#3B3540"), text: v("#3B2F33", "#F7EFEA"),
  muted: v("#75636A", "#B7A9B0"), accent: v("#0AA5DE", "#4CCBF5"), line: v("#0AA5DE", "#4CCBF5"), shadow: v("#3B1F1426", "#00000059"),
  amber: { type: "color", value: "#F7C98B" }, green: { type: "color", value: "#BFDDB4" }
});
const pg = Pages()[0].id;
Get(pg, (n, c) => { if (c.depth === 1) { c.skipChildren(); return n.id; } }).forEach((id) => Delete(id));
const ids = {};
const screen = (id, name, col, line_, dark) => (ids[id] = U.screen(pg, name, col * 1360, line_ * 960 + 60, dark));
const label = (text, line_) => T(pg, text, 34, 900, "#3B2F33", { x: 0, y: line_ * 960 - 4 });
const INK = "#2B1710";
const wrap = (p, text, size, weight, fill, width, more) => T(p, text, size, weight, fill, Object.assign({ textGrowth: "fixed-width", width, lineHeight: 1.35 }, more || {}));
const top = (s, title) => { T(s, title, 30, 900, null, { x: 54, y: 38 }); pill(B(s, "Top right", { x: 700, y: 34, width: 544, height: 46, justifyContent: "end" }), {}); };
const SIGN = { menu: "@list", view: "@copy" };
const NAME = { left: "Left Legion", right: "Right Legion", menu: "Menu", view: "View" };

// What the four do for each choice. `[in Uchii, in games]`
const Q = "Quick settings", UM = "Uchii's menu", SM = "Steam's menu", SQ = "Steam's quick access", GV = "The game's View", GM = "The game's Menu";
const DOES = {
  right: { left: [UM, SM], menu: [UM, GM], view: [Q, GV], right: [Q, Q] },
  left: { left: [Q, Q], menu: [UM, GM], view: [Q, GV], right: [UM, SM] },
  menu: { left: [Q, GV], menu: [Q, Q], view: [UM, SM], right: [UM, GM] },
  view: { left: [Q, GV], menu: [UM, SM], view: [Q, Q], right: [UM, GM] },
  back: { left: [UM, SM], menu: [UM, GM], view: [Q, GV], right: [Q, SQ] }
};
const TIP = {
  right: ["Right Legion opens quick settings.", "View and Menu stay the game's."],
  menu: ["Menu opens quick settings, so Right Legion is the game's Menu now.", "View and Left Legion trade places too."],
  back: ["Y1 opens quick settings. Nothing had to trade places.", "The Legion buttons are Steam's in games."]
};

// The drawing with what each button does: it follows the choice, nobody sets it.
const drawing = (s, pick) => {
  const does = DOES[pick], lit = pick === "back" ? [] : [pick];
  device(s, 350, 104, lit);
  const line = (id, x, y, w, h, g) => Insert(s, { type: "path", name: "Line to " + id, x, y, width: w, height: h, viewBox: [0, 0, w, h], geometry: g, stroke: lit.includes(id) ? "$line" : "$muted", strokeWidth: lit.includes(id) ? 5 : 3, strokeLinecap: "round", strokeLinejoin: "round" });
  line("left", 306, 128, 100, 2, "M0 1 H100"); line("menu", 306, 274, 92, 2, "M0 1 H92"); line("view", 306, 307, 92, 45, "M0 45 H22 V0 H92"); line("right", 874, 128, 100, 2, "M0 1 H100");
  const card = (id, x, y, name, sign, what, on) => {
    const c = B(s, "What " + id + " does", { x, y, width: 270, height: 106, cornerRadius: 22, fill: "$panel", layout: "vertical", gap: 3, padding: [11, 14, 11, 16] });
    const t = B(c, "Title " + id, { width: "fill_container", gap: 8, alignItems: "center", height: 28 });
    if (sign) glyph(t, sign);
    T(B(t, "Name " + id, { width: "fill_container" }), name, 19, 900);
    if (on) { const u = B(t, "Uchii button", { height: 24, padding: [0, 10], cornerRadius: 12, fill: "$accent", alignItems: "center" }); T(u, "Uchii", 14, 900, INK); }
    [["In Uchii", 0], ["In games", 1]].forEach((k) => { const r = B(c, k[0] + " " + id, { width: "fill_container", gap: 8, alignItems: "center", height: 24 }); T(B(r, "Label", { width: 70 }), k[0], 15, 700, "$muted"); T(r, what[k[1]], 17, 800); });
  };
  [["left", 36, 92], ["menu", 36, 208], ["view", 36, 324], ["right", 974, 92]].forEach(([id, x, y]) => card(id, x, y, NAME[id], SIGN[id], does[id], id === pick));
  if (pick === "back") card("back", 974, 324, "Y1, on the back", null, [Q, Q], true);
  const tip = B(s, "Tip", { x: 326, y: 384, width: 628, height: 52, layout: "vertical", alignItems: "center" });
  T(tip, TIP[pick][0], 18, 900); T(tip, TIP[pick][1], 17, 700, "$muted");
};

const tile = (p, o) => {
  const t = B(p, "Choice " + o.name, { width: 228, height: 88, cornerRadius: 22, fill: o.on ? "$well" : "$bg", stroke: o.on ? "$line" : undefined, strokeWidth: o.on ? 4 : 0, strokeAlignment: "inner", padding: [0, 16], gap: 12, alignItems: "center" });
  if (o.used) { const w = B(t, "Sign", { width: 30, justifyContent: "center" }); I(w, "check-circle", 28); } else if (o.sign) { const w = B(t, "Sign", { width: 30, justifyContent: "center" }); glyph(w, o.sign); } else { const w = B(t, "Sign", { width: 30, justifyContent: "center" }); I(w, o.icon, 28); }
  const w = B(t, "Words " + o.name, { layout: "vertical", width: "fill_container" });
  T(w, o.name, 19, 900); T(w, o.sub, 15, 700, "$muted");
  return t;
};
// Plan A, the page of the handheld.
const uchiiButton = (id, title, col, line_, o) => {
  const s = screen(id, title, col, line_, o.dark);
  page(s, o);
  hints(s, [["B", "Back"], ["A", o.does || "Use this"]]);
};
const page = (s, o) => {
  top(s, "Uchii button");
  drawing(s, o.pick);
  const c = B(s, "Choices", { x: 36, y: 452, width: 744, height: 270, cornerRadius: 34, fill: "$panel", layout: "vertical", gap: 8, padding: [14, 18], effect: shadow });
  head(c, "On your Legion Go", true);
  const two = [["right", "Right Legion", null, "circle", "As built"], ["menu", "Menu", "@list", null, "Trades with Right"], ["back", o.pick === "back" ? "Y1, on the back" : "Another button", null, "hand-pointing", o.pick === "back" ? "Press for another" : "Any, just press it"], ["left", "Left Legion", null, "circle", "As built"], ["view", "View", "@copy", null, "Trades with Left"], ["off", "None", null, "prohibit", "All stay Steam's"]];
  for (const part of [two.slice(0, 3), two.slice(3)]) { const r = B(c, "Choices in a row", { gap: 12 }); for (const [k, name, sign, icon, sub] of part) tile(r, { name, sign, icon, sub, on: o.at === k, used: o.pick === k }); }
  const m = B(s, "More", { x: 796, y: 452, width: 448, height: 270, cornerRadius: 34, fill: "$panel", layout: "vertical", gap: 2, padding: [14, 14], effect: shadow });
  head(m, "Other controllers", true);
  row(m, { icon: "game-controller", text: "8BitDo Ultimate 2", sub: "Connected now", value: "Right back", tall: 66 });
  row(m, { icon: "game-controller", text: "Any other", value: "Hold View + Menu", tall: 56 });
  row(m, { icon: "fast-forward", text: "Shortcuts", sub: "Hold the button and press", value: "RT, X, Y", tall: 66 });
};

label("A  One Uchii button: pick it once, and the rest follows", 0);
{ const s = screen("a1-controls", "A1 Settings > Controls with one row for it", 0, 0);
  const l = panes(s, 4, { says: "Opens quick settings, in Uchii and over a game. Hold it and press another button to fast forward, save or load." });
  row(l, { icon: "circle", text: "Uchii button", value: "Right Legion", on: true });
  row(l, { icon: "fast-forward", text: "Shortcuts in emulated games", value: "RT, X, Y" });
  row(l, { icon: "disc", text: "Wii controller", value: "Wii Remote and Nunchuk" });
  row(l, { icon: "swap", text: "Confirm in Uchii with", value: "Bottom button (A)" });
  row(l, { icon: "circles-four", text: "Button icons", value: "Automatic" });
  row(l, { icon: "arrow-counter-clockwise", text: "Reset controls" });
  hints(s, [["B", "Back"], ["A", "Open"]]); }
uchiiButton("a2-legion", "A2 As built: Right Legion", 1, 0, { pick: "right", at: "menu" });
uchiiButton("a3-menu", "A3 Menu is picked, so the pairs trade places", 2, 0, { pick: "menu", at: "menu", does: "In use" });
uchiiButton("a4-back", "A4 A back button is picked, so nothing trades places", 3, 0, { pick: "back", at: "back", does: "Press another" });

// Listening, over the page.
const ask = (s, big, mark, title, text, kind, buttons) => {
  const c = B(s, "Card", { x: 260, y: 170, width: 760, height: 430, cornerRadius: 40, fill: "$panel", layout: "vertical", gap: 16, padding: 34, alignItems: "center", justifyContent: "center", effect: shadow });
  const r = B(c, "Ring", { width: 124, height: 124, cornerRadius: 62, fill: kind === "wait" ? "$well" : "$accent", stroke: kind === "wait" ? "$line" : undefined, strokeWidth: kind === "wait" ? 5 : 0, strokeAlignment: "inner", justifyContent: "center", alignItems: "center" });
  if (mark.startsWith("@")) I(r, mark.slice(1), 58, kind === "wait" ? "$text" : INK); else T(r, mark, 40, 900, INK);
  T(c, title, 30, 900);
  wrap(c, text, 19, 700, "$muted", 620, { textAlign: "center" });
  if (buttons) { const b = B(c, "Buttons", { gap: 12 }); buttons.forEach(([t, on]) => { const x = B(b, "Button " + t, { height: 54, padding: [0, 24], cornerRadius: 27, fill: "$well", stroke: on ? "$line" : undefined, strokeWidth: on ? 4 : 0, strokeAlignment: "inner", alignItems: "center" }); T(x, t, 19, 900); }); }
};
const layer = (id, title, col, line_) => { const s = screen(id, title, col, line_); page(s, { pick: "right", at: "back" }); B(s, "Dim", { layoutPosition: "absolute", x: 0, y: 0, width: 1280, height: 800, fill: "#3B2F33B3" }); return s; };
const light = (s, list) => { const h = B(s, "Hints on dim", { x: 36, y: 738, width: 1208, height: 42, gap: 20, justifyContent: "end", alignItems: "center" }); list.forEach(([m, t]) => { const g = B(h, "Hint " + t, { gap: 8, alignItems: "center" }); glyph(g, m, "#F7EFEA", "#3B2F33"); T(g, t, 17, 800, "#F7EFEA"); }); };
{ const s = layer("a5-listen", "A5 It listens", 0, 1);
  ask(s, true, "@hand-pointing", "Press the button you want", "Any button, on any controller: a back button, a macro button or one beside the screen. Or hold two together.", "wait");
  light(s, [["B", "Hold to cancel"]]); }
{ const s = layer("a6-found", "A6 It heard a back button", 1, 1);
  ask(s, true, "PR", "Right back button", "On your 8BitDo Ultimate 2. Nothing else uses it, so a short press opens quick settings. Try it now.", "found", [["Use this button", true], ["Press another", false]]);
  light(s, [["B", "Cancel"], ["A", "Use"]]); }

// Every answer it can give.
{ const s = screen("a7-answers", "A7 What it can answer", 2, 1);
  T(s, "What Uchii answers to a press", 30, 900, null, { x: 54, y: 38 });
  const all = [
    ["good", "PR", "Only this button sends it", "Back and macro buttons with a signal of their own, Share, Capture.", "Short press"],
    ["good", "@list", "Menu, on the handheld", "A Legion button becomes the game's Menu, so the game still has one.", "Short press"],
    ["good", "View + Menu", "Games use it too", "On other controllers nothing can stand in for it. The game hears it as well.", "Hold half a second"],
    ["good", "Xbox", "Steam or Windows uses it", "A short press stays theirs. Shortcuts stay on View.", "Hold half a second"],
    ["bad", "A", "Games need A", "Did you press a back button? It only repeats A. Switch the controller to D mode, then try again.", "Cannot be used"],
    ["bad", "?", "Uchii heard nothing", "This button sends nothing to the computer. Try its maker's app.", "Press another"]
  ];
  all.forEach(([kind, mark, title, text, how], i) => {
    const c = B(s, "Answer " + title, { x: 36 + (i % 3) * 410, y: 100 + Math.floor(i / 3) * 314, width: 388, height: 298, cornerRadius: 34, fill: "$panel", layout: "vertical", gap: 10, padding: 24, effect: shadow });
    const h = B(c, "Top " + title, { width: "fill_container", height: 54, alignItems: "center", justifyContent: "space_between" });
    const k = B(h, "Key " + mark, { height: 52, width: mark.length > 2 && !mark.startsWith("@") ? "fit_content" : 52, padding: mark.length > 2 && !mark.startsWith("@") ? [0, 18] : 0, cornerRadius: 26, fill: kind === "good" ? "$accent" : "$well", justifyContent: "center", alignItems: "center" });
    if (mark.startsWith("@")) I(k, mark.slice(1), 28, INK); else T(k, mark, 20, 900, kind === "good" ? INK : "$text");
    badge(h, kind, 34);
    T(c, title, 22, 900); wrap(c, text, 17, 700, "$muted", 340);
    B(c, "Space", { height: "fill_container", width: 10 });
    const p = B(c, "How " + how, { height: 34, padding: [0, 14], cornerRadius: 17, fill: kind === "good" ? "$green" : "$amber", alignItems: "center" }); T(p, how, 16, 900, INK);
  });
  hints(s, [["B", "Back"]]); }
uchiiButton("a8-dark", "A8 The page in dark", 3, 1, { pick: "menu", at: "menu", does: "In use", dark: true });

// ---------------------------------------------------------------- B
label("B  A button for each thing: a table to fill in", 2);
const table = (id, title, col, dark) => {
  const s = screen(id, title, col, 2, dark);
  top(s, "Buttons");
  const c = B(s, "Table", { x: 36, y: 96, width: 1208, height: 626, cornerRadius: 40, fill: "$panel", layout: "vertical", gap: 2, padding: [18, 22], effect: shadow });
  const keys = (p, list, on) => { const b = B(p, "Buttons " + list.join(" "), { width: 300, height: 52, cornerRadius: 20, gap: 8, padding: [0, 14], alignItems: "center", fill: on ? "$well" : undefined, stroke: on ? "$line" : undefined, strokeWidth: on ? 4 : 0, strokeAlignment: "inner" }); if (!list.length) T(b, "Not set", 18, 700, "$muted"); list.forEach((k, i) => { if (i) T(b, "+", 18, 900, "$muted"); glyph(b, k); }); };
  const line = (icon, text, sub, one, two, on) => { const r = B(c, "Line " + text, { width: "fill_container", height: 66, gap: 14, padding: [0, 10], alignItems: "center" }); I(r, icon, 28); const w = B(r, "Words " + text, { layout: "vertical", width: "fill_container" }); T(w, text, 20, 800); if (sub) T(w, sub, 15, 700, "$muted"); keys(r, one, on); keys(r, two); };
  const h = B(c, "Columns", { width: "fill_container", height: 34, gap: 14, padding: [0, 10], alignItems: "center" }); T(B(h, "First column", { width: "fill_container" }), "What it does", 16, 800, "$muted"); for (const t of ["Legion Go", "8BitDo Ultimate 2"]) T(B(h, "Column " + t, { width: 300, padding: [0, 14] }), t, 16, 800, "$muted");
  line("sliders-horizontal", "Quick settings", "In Uchii and over a game", ["Menu"], ["PR"], true);
  line("list", "Uchii's menu", "In Uchii", ["View"], ["Menu"]);
  line("house-simple", "Steam's menu", "In games", ["View"], ["Xbox"]);
  line("fast-forward", "Fast forward", "In emulated games", ["Menu", "RT"], ["View", "RT"]);
  line("floppy-disk", "Save state", "", ["Menu", "X"], ["L4"]);
  line("clock-counter-clockwise", "Load state", "", ["Menu", "Y"], ["R4"]);
  line("copy", "The game's View", "Lost its button: give it one", [], ["View"]);
  line("list", "The game's Menu", "In games", ["Right Legion"], ["Menu"]);
  hints(s, [["B", "Back"], ["X", "Clear"], ["A", "Press a button for it"]]);
};
table("b1-table", "B1 The table", 0);
// ---------------------------------------------------------------- C
label("C  Four presets, without listening", 3);
{ const s = screen("c1-presets", "C1 One row, four answers", 0, 3);
  const l = panes(s, 4, { says: "Menu then opens quick settings, and Right Legion is the game's Menu." });
  head(l, "Open quick settings over a game with", true);
  const o = (text, sub, used, on) => row(l, { icon: used ? "check-circle" : "circle", text, sub, on, tall: 76 });
  o("The button beside the screen", "Right Legion. Only on handhelds", true);
  o("Menu", "On the handheld it trades places with Right Legion", false, true);
  o("Hold View + Menu", "Any controller", false);
  o("Hold the Xbox button", "Any controller that has one", false);
  o("Nothing", "All buttons stay Steam's and the game's", false);
  hints(s, [["B", "Back"], ["A", "Use this"]]); }

WriteAsset("names.json", JSON.stringify(ids));
Export(Object.values(ids), "png", "./exports", { scale: 1 });
