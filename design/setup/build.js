// Draws every screen anew. In pen.dev's `execute`:
// new Function("Insert","Get","Pages","Delete","ReadAsset","WriteAsset","Export","SetVariables", ReadAsset("build.js"))(Insert,Get,Pages,Delete,ReadAsset,WriteAsset,Export,SetVariables)
const U = new Function("Insert", ReadAsset("ui.js"))(Insert);
const STEAM = U.STEAM;
const P = new Function("Insert", "U", "STEAM", ReadAsset("parts.js"))(Insert, U, STEAM);
const { T, I, B, at, wrap, line, head, card, button, buttons, hints, SKIP, WALK, steps, STEPS, title, qr, accents, modes, covers, face, dim, sign, glyph, ring, badge, FOCUS } = P;
const v = (a, b) => ({ type: "color", value: [{ value: a, theme: { mode: "light" } }, { value: b, theme: { mode: "dark" } }] });
SetVariables({
  bg: v("#F6EFE9", "#1D1A20"), panel: v("#FFFDFB", "#29252D"), well: v("#EADFD6", "#3B3540"), text: v("#3B2F33", "#F7EFEA"),
  muted: v("#75636A", "#B7A9B0"), accent: v("#0AA5DE", "#4CCBF5"), line: v("#0AA5DE", "#4CCBF5"), shadow: v("#3B1F1426", "#00000059"),
  amber: { type: "color", value: "#F7C98B" }, green: { type: "color", value: "#BFDDB4" }
});
const pg = Pages()[0].id;
Get(pg, (n, c) => { if (c.depth === 1) { c.skipChildren(); return n.id; } }).forEach((id) => Delete(id));
const ids = {};
const HOME = "../menus/now-home.jpg";
const screen = (id, name, col, row, dark, back) => (ids[id] = U.screen(pg, name, col * 1360, row * 960 + 60, dark, back));
const label = (text, row) => T(pg, text, 34, 900, "#3B2F33", { x: 0, y: row * 960 - 4 });

// ---------------------------------------------------------------- A, step by step
label("A  Step by step", 0);
const hello = (id, name, col, row) => {
  const s = screen(id, name, col, row);
  B(s, "Icon", at(64, 150, 92, 92, { fill: [{ type: "image", url: "../../docs/images/icon.png", mode: "contain" }] }));
  T(s, "Welcome to Uchii", 52, 900, "$text", { x: 64, y: 262 });
  T(s, "Press the button you use to say yes.", 27, 800, "$text", { x: 64, y: 340 });
  T(s, "On most controllers that is the bottom one. Uchii learns which controller you hold from it, and uses its signs. Or tap one on the screen.", 20, 700, "$muted", Object.assign({ x: 64, y: 386 }, wrap(520)));
  face(s, 790, 200);
  const r = B(s, "Looking", { x: 64, y: 556, height: 64, padding: [0, 24, 0, 18], gap: 14, cornerRadius: 32, fill: "$panel", alignItems: "center", effect: P.shadow });
  ring(r, 30, 0.3); T(r, "Looking for your games", 19, 800); T(r, "214 so far", 19, 700, "$muted");
  hints(s, [["Menu", "Skip setup"]], []);
};
hello("a1-hello", "A1 Hello", 0, 0);

{ const s = screen("a2-games", "A2 Games", 1, 0);
  steps(s, STEPS, 0); title(s, "366 games found", "Turn off what you do not want to see. Your files stay as they are.");
  const l = card(s, "Stores", 54, 168, 574, 318); head(l, "On this device");
  line(l, { icon: "steam-logo", text: "Steam", value: "42 games", toggle: true }); line(l, { icon: "rocket-launch", text: "Epic Games", value: "6 games", toggle: true });
  line(l, { icon: "shield", text: "Heroic", value: "Not found", dim: true });
  const r = card(s, "Emulated games", 652, 168, 574, 318); head(r, "Emulated games");
  line(r, { icon: "folder", text: "318 games for 9 systems", sub: "SD card > Emulation > roms", toggle: true, tall: 60 });
  line(r, { icon: "question", text: "Which system is “Old games”?", value: "8 files", need: "1", end: "go" });
  line(r, { icon: "folder-plus", text: "Add a folder", end: "go" }); line(r, { icon: "cloud", text: "Games on your RomM server", value: "Connect", end: "go" });
  covers(s, 516, 105.5);
  buttons(s, [["Next", { main: true, on: true }]]); hints(s, SKIP, [...WALK, ["A", "Next"]]); }

{ const s = screen("a3-emulators", "A3 Emulators, only when one is missing", 2, 0);
  steps(s, STEPS, 1); title(s, "2 emulators are missing", "287 of your emulated games are ready. These two start the other 31.");
  const l = card(s, "Missing", 54, 168, 700, 300); head(l, "Install from Flathub, free");
  line(l, { icon: "disc", text: "PCSX2", sub: "PlayStation 2, 12 games", value: "About 44 MB", tick: true });
  line(l, { icon: "disc", text: "PPSSPP", sub: "PlayStation Portable, 19 games", value: "About 26 MB", tick: true });
  line(l, { kind: "bad", text: "PlayStation 2 also needs a BIOS file", sub: "From your own console. Choose the folder it is in.", end: "go" });
  const k = card(s, "Used before", 54, 486, 700, 100); line(k, { icon: "sliders-horizontal", text: "Dolphin keeps your settings", sub: "You used it before. Its saves stay where they are.", value: "Your own", end: "turn" });
  const r = card(s, "Ready", 778, 168, 448, 418, { padding: [16, 14] }); head(r, "Ready to play");
  for (const [n, c] of [["Nintendo Entertainment System", 41], ["Super Nintendo", 58], ["Nintendo 64", 22], ["Game Boy Advance", 74], ["GameCube", 14], ["Mega Drive", 42], ["PlayStation", 36]]) {
    const x = B(r, "Ready " + n, { width: "fill_container", height: 46, padding: [0, 18], gap: 12, alignItems: "center" }); badge(x, "good", 24); T(B(x, "Name " + n, { width: "fill_container" }), n, 18, 800); T(x, String(c), 18, 700, "$muted"); }
  T(s, "They download while you go on.", 18, 700, "$muted", { x: 64, y: 677 });
  buttons(s, [["Not now", {}], ["Install 2 and go on", { main: true, on: true, icon: "download-simple" }]]); hints(s, SKIP, [...WALK, ["A", "Install"]]); }

const look = (id, name, col, row, dark) => {
  const s = screen(id, name, col, row, dark);
  steps(s, STEPS, 2); title(s, "How should it look?", "The whole screen changes as you choose.");
  const l = card(s, "Choices", 54, 168, 430, 449, { gap: 8 }); modes(l, dark ? "dark" : "auto", true, 104);
  head(l, "Accent colour"); accents(l, dark, 32);
  line(l, { icon: "squares-four", text: "Games", value: "Usual size", end: "turn", tall: 52 }); line(l, { icon: "clock", text: "Clock", value: "12-hour", end: "turn", tall: 52 });
  line(l, { icon: "speaker-high", text: "Sounds", toggle: true, tall: 52 });
  B(s, "Your home screen", at(508, 168, 718, 449, { cornerRadius: 34, fill: [{ type: "image", url: dark ? "../../docs/images/home-dark.webp" : "../../docs/images/home-light.webp", mode: "cover" }], stroke: "$well", strokeWidth: 3, strokeAlignment: "outer" }));
  buttons(s, [["Next", { main: true }]]); hints(s, SKIP, [...WALK, ["A", "Use this"]]); };
look("a4-look", "A4 Look", 3, 0, false); look("a4-look-dark", "A4 Look, the moment Dark is chosen", 4, 0, true);

{ const s = screen("a5-buttons", "A5 Buttons, for the handheld in use", 5, 0);
  steps(s, STEPS, 3); title(s, "One button to remember", "It opens quick settings: volume, brightness, save, load and close the game.");
  U.device(s, 350, 176, ["right"]);
  Insert(s, { type: "path", name: "Line to the button", x: 874, y: 200, width: 76, height: 2, viewBox: [0, 0, 76, 2], geometry: "M0 1 H76", stroke: "$line", strokeWidth: 5, strokeLinecap: "round" });
  const c = B(s, "The button", at(950, 168, 276, 112, { cornerRadius: 26, fill: "$panel", layout: "vertical", gap: 4, padding: [16, 20], effect: P.shadow })); T(c, "Right Legion", 22, 900); T(c, "Press it now to try it. Nothing opens yet.", 16, 700, "$muted", wrap(236));
  const l = card(s, "Choices", 54, 468, 1172, 158, { padding: [16, 14] });
  line(l, { icon: "sliders-horizontal", text: "In a game it opens", value: "Uchii's quick settings", end: "turn", sub: "Steam's own menu is then on the left Legion button." , tall: 62 });
  line(l, { icon: "swap", text: "Trade the Legion buttons with View and Menu", sub: "For those who press the wrong ones by habit.", toggle: false, tall: 62 });
  buttons(s, [["Next", { main: true, on: true }]]); hints(s, SKIP, [...WALK, ["A", "Next"]]); }

{ const s = screen("a6-accounts", "A6 Accounts", 6, 0);
  steps(s, STEPS, 4); title(s, "Connect what you use", "All of it can wait. Uchii works without any account.");
  const q = card(s, "Scan", 54, 168, 400, 466, { alignItems: "center", gap: 14, padding: [30, 24] }); qr(q, 268); T(q, "Scan it with your phone", 22, 900); T(q, "Paste your keys there. They go straight to this device, over your own Wi-Fi.", 17, 700, "$muted", Object.assign(wrap(330), { textAlign: "center" }));
  [["image", "SteamGridDB", "More covers, banners and logos", "Connected", true], ["medal", "RetroAchievements", "Your points, and what you unlock in older games", "Not set up"], ["cloud", "RomM", "Games and saves from your own server", "Not set up"]].forEach((a, i) => {
    const c = B(s, "Service " + a[1], at(478, 168 + i * 158, 748, 150, { cornerRadius: 34, fill: "$panel", padding: [0, 30], gap: 22, alignItems: "center", effect: P.shadow }));
    const d = B(c, "Sign", { width: 64, height: 64, cornerRadius: 32, fill: "$well", justifyContent: "center", alignItems: "center" }); I(d, a[0], 34);
    const w = B(c, "Words", { layout: "vertical", gap: 2, width: "fill_container" }); T(w, a[1], 24, 900); T(w, a[2], 18, 700, "$muted");
    if (a[4]) badge(c, "good", 28); T(c, a[3], 18, 800, a[4] ? "$text" : "$muted"); });
  buttons(s, [["Next", { main: true, on: true }]]); hints(s, SKIP, [...WALK, ["A", "Next"]]); }

{ const s = screen("a7-ready", "A7 Ready", 7, 0);
  title(s, "All set", "366 games are on your home screen.");
  const pill = B(s, "Still going on", { x: 820, y: 76, width: 406, height: 50, justifyContent: "end" }); const r = B(pill, "Installing", { height: 50, padding: [0, 20, 0, 12], gap: 12, cornerRadius: 25, fill: "$panel", alignItems: "center" }); ring(r, 28, 0.4); T(r, "Installing PCSX2", 18, 800); T(r, "1 of 2", 18, 700, "$muted");
  [["Menu", "Uchii's menu", "Arrange your home screen, add widgets, open the settings."], ["Right Legion", "Quick settings", "Also over a game, to save, load or close it."], ["X", "More for a game", "Its artwork, its place and what starts it."]].forEach((t, i) => {
    const c = B(s, "Tip " + t[1], at(54 + i * 398, 172, 376, 184, { cornerRadius: 34, fill: "$panel", layout: "vertical", gap: 8, padding: [26, 28], effect: P.shadow })); glyph(c, t[0]); T(c, t[1], 23, 900); T(c, t[2], 18, 700, "$muted", wrap(318)); });
  const l = card(s, "Last questions", 54, 380, 774, 252, { padding: [20, 14], gap: 8 }); head(l, "Before you go");
  line(l, { icon: "power", text: "Open Uchii when Game Mode starts", sub: "Steam starts as usual, and opens Uchii a few seconds later.", toggle: false, tall: 78 }); line(l, { icon: "sparkle", text: "Tell me about new versions", sub: "Asks GitHub once a week. Uchii never installs one by itself.", toggle: false, tall: 78 });
  const g = card(s, "Guides", 850, 380, 376, 252, { layout: "horizontal", padding: [0, 24], gap: 18, alignItems: "center" }); qr(g, 150); const w = B(g, "Words", { layout: "vertical", gap: 6 }); T(w, "Guides", 23, 900); T(w, "How everything works, on your phone.", 17, 700, "$muted", wrap(154));
  buttons(s, [["Go to your games", { main: true, on: true, icon: "house-simple" }]]); hints(s, [], [["B", "Back"], ["A", "Done"]]); }

// ---------------------------------------------------------------- B, one page
label("B  One page, already filled in", 1);
hello("b1-hello", "B1 Hello, the same as A1", 0, 1);
const parts = (s, rows, now, w) => {
  const c = card(s, "Parts", 54, 168, w || 560, 466, { gap: 4, padding: [14, 12] });
  rows.forEach((r, i) => line(c, Object.assign({ end: "go", tall: 84 }, r, { on: i === now })));
  return c;
};
const PARTS = [{ icon: "storefront", text: "Games", sub: "366 from Steam, Epic Games and your SD card" }, { icon: "disc", text: "Emulators", sub: "2 are missing, for 31 games", need: "2" }, { icon: "palette", text: "Look", sub: "Light and dark by time, Pool blue" }, { icon: "game-controller", text: "Buttons", sub: "Right Legion opens quick settings" }, { icon: "key", text: "Accounts", sub: "None yet, and none needed" }];
const pane = (s, name) => { const c = card(s, name, 638, 168, 588, 466, { padding: [22, 18], gap: 8 }); T(B(c, "Title " + name, { padding: [0, 14, 6, 14] }), name, 25, 900); return c; };
{ const s = screen("b2-review", "B2 Everything on one page", 1, 1);
  title(s, "Uchii is ready", "It chose these for your Legion Go. Start now, or change something first.");
  parts(s, PARTS, -1); const c = pane(s, "Emulators");
  line(c, { icon: "disc", text: "PCSX2", sub: "PlayStation 2, 12 games", value: "About 44 MB", tick: true }); line(c, { icon: "disc", text: "PPSSPP", sub: "PSP, 19 games", value: "About 26 MB", tick: true });
  line(c, { kind: "bad", text: "PlayStation 2 needs a BIOS file", sub: "Choose the folder it is in.", end: "go" });
  T(B(c, "Note", { padding: [10, 18] }), "They download while you look around your home screen. Untick one to leave it out.", 17, 700, "$muted", wrap(500));
  buttons(s, [["Install 2 and start", { main: true, on: true, icon: "play" }]]); hints(s, [], [["B", "Back"], ["A", "Start"]]); }
{ const s = screen("b3-change", "B3 Changing one part", 2, 1);
  title(s, "Uchii is ready", "It chose these for your Legion Go. Start now, or change something first.");
  const c0 = parts(s, PARTS.map((r) => (r.text === "Look" ? Object.assign({}, r, { sub: "Light, Pool blue" }) : r)), -1); const c = pane(s, "Look"); modes(c, "light", true, 154); head(c, "Accent colour"); accents(c, false, 44);
  line(c, { icon: "squares-four", text: "Games", value: "Usual size", end: "turn", tall: 50 }); line(c, { icon: "clock", text: "Clock", value: "12-hour", end: "turn", tall: 50 });
  Insert(c0, { type: "rectangle", name: "Here", layoutPosition: "absolute", x: 8, y: 220, width: 5, height: 30, cornerRadius: 3, fill: "$accent" });
  buttons(s, [["Install 2 and start", { main: true, icon: "play" }]]); hints(s, [], [["B", "Back to the list"], ["A", "Use this"]]); }

// ---------------------------------------------------------------- C, home first
label("C  Home first, questions when they matter", 2);
const tile = (s, on) => {
  B(s, "Cover the old tile", at(20, 410, 314, 160, { fill: "$bg" }));
  const c = B(s, "Setup tile", at(36, 426, 282, 131, { cornerRadius: 28, fill: "$panel", padding: [0, 20], gap: 16, alignItems: "center", effect: P.shadow }));
  const r = B(c, "How far", { width: 62, height: 62, layout: "none" }); ring(r, 62, 0.4); T(r, "2/5", 17, 900, "$text", { x: 17, y: 20 });
  const w = B(c, "Words", { layout: "vertical", gap: 2 }); T(w, "Finish setting up", 19, 900); T(w, "Emulators are next", 16, 700, "$muted");
  if (on) B(s, "Ring", at(27, 417, 300, 149, { cornerRadius: 36, stroke: "$line", strokeWidth: 5, strokeAlignment: "inner" })); };
const foot = (s) => { B(s, "Cover the hints", at(0, 726, 1280, 74, { fill: "$bg" })); };
{ const s = screen("c1-home", "C1 The home screen at once", 0, 2, false, HOME); tile(s, true); foot(s);
  hints(s, [["Y", "Search"]], [["Menu", "Menu"], ["X", "Hide this"], ["A", "Open"]]); }
{ const s = screen("c2-list", "C2 What is left", 1, 2, false, HOME); tile(s); foot(s); dim(s);
  const c = card(s, "List", 664, 24, 592, 692, { cornerRadius: 40, padding: [26, 20], gap: 6 }); T(B(c, "Title", { padding: [0, 16, 4, 16] }), "Finish setting up", 28, 900); T(B(c, "Sub", { padding: [0, 16, 10, 16] }), "In any order, and only if you like.", 18, 700, "$muted");
  for (const r of [{ kind: "good", text: "Find your games", sub: "366 from Steam, Epic Games and your SD card" }, { kind: "good", text: "Learn your controller", sub: "Legion Go, yes is A" }, { icon: "disc", text: "Install 2 emulators", sub: "For 31 games, about 70 MB", on: true }, { icon: "palette", text: "Choose a look", sub: "Light, dark and a colour" }, { icon: "key", text: "Connect accounts", sub: "More covers, achievements, your server" }]) line(c, Object.assign({ end: r.kind ? undefined : "go", tall: 84 }, r));
  T(B(c, "Note", { padding: [14, 18] }), "The tile goes when all of it is done, or when you hide it.", 17, 700, "$muted", wrap(510));
  const h = B(s, "Hints", { x: 644, y: 738, width: 600, height: 42, gap: 20, justifyContent: "end", alignItems: "center" }); for (const [g, t] of [["B", "Close"], ["A", "Install"]]) { const k = B(h, "Hint " + t, { gap: 8, alignItems: "center" }); glyph(k, g); T(k, t, 17, 800); } }
{ const s = screen("c3-moment", "C3 Asked at the moment it matters", 2, 2, false, HOME); foot(s); dim(s);
  const c = card(s, "Ask", 330, 150, 620, 446, { cornerRadius: 40, padding: [30, 22], gap: 8 }); T(B(c, "Title", { padding: [0, 16] }), "PlayStation 2 is not ready yet", 28, 900); T(B(c, "Sub", { padding: [0, 16, 10, 16] }), "You opened it for the first time. Its 12 games need two things.", 18, 700, "$muted", wrap(530));
  line(c, { icon: "download-simple", text: "Install PCSX2", sub: "Free, from Flathub, about 44 MB", on: true, end: "go", tall: 84 }); line(c, { icon: "cpu", text: "Add your BIOS folder", sub: "A file from your own console", end: "go", tall: 84 }); line(c, { icon: "wrench", text: "Use an emulator of your own", end: "go", tall: 64 }); line(c, { icon: "clock", text: "Not now", tall: 64 });
  const h = B(s, "Hints", { x: 644, y: 738, width: 600, height: 42, gap: 20, justifyContent: "end", alignItems: "center" }); for (const [g, t] of [["B", "Not now"], ["A", "Install"]]) { const k = B(h, "Hint " + t, { gap: 8, alignItems: "center" }); glyph(k, g); T(k, t, 17, 800); } }

// ---------------------------------------------------------------- again, and when little is found
label("Running it again, and when nothing is found", 3);
{ const s = screen("r1-settings", "R1 In the settings", 0, 3);
  const c = U.panes(s, 7, { says: "Go through the setup once more, change one part, or start fresh. Nothing changes until you choose something." });
  line(c, { icon: "tag", text: "Version of Uchii", value: "0.9.0" }); line(c, { icon: "arrows-clockwise", text: "Look for a new version" }); line(c, { icon: "calendar-blank", text: "Check by itself", value: "Off", end: "turn" });
  head(c, "Help"); line(c, { icon: "magic-wand", text: "Set up Uchii again", on: true, end: "go" }); line(c, { icon: "book-open", text: "Guides", end: "go" }); line(c, { icon: "warning-circle", text: "Problems and reports", end: "go" }); line(c, { icon: "scroll", text: "Licences", end: "go" });
  hints(s, [], [["B", "Back"], ["A", "Open"]]); }
{ const s = screen("r2-again", "R2 Set up again: as it is now", 1, 3);
  title(s, "Set up Uchii again", "This is how it is now. Change one part, or go through all of it.");
  parts(s, [{ icon: "storefront", text: "Games", sub: "381 from Steam, Epic Games and your SD card" }, { icon: "disc", text: "Emulators", sub: "4 here, none missing" }, { icon: "palette", text: "Look", sub: "Dark, Orange" }, { icon: "game-controller", text: "Buttons", sub: "Right Legion opens quick settings" }, { icon: "key", text: "Accounts", sub: "SteamGridDB and RomM" }], 0);
  const c = pane(s, "Games"); line(c, { icon: "steam-logo", text: "Steam", value: "51 games", toggle: true }); line(c, { icon: "rocket-launch", text: "Epic Games", value: "6 games", toggle: true }); line(c, { icon: "folder", text: "324 games for 10 systems", sub: "SD card > Emulation > roms", toggle: true });
  line(c, { icon: "sparkle", text: "15 new since the last setup", sub: "On your home screen already" });
  const b = B(s, "Left button", { x: 47, y: 654, height: 68, alignItems: "center" }); button(b, "Start fresh", { icon: "arrow-counter-clockwise" });
  buttons(s, [["Go through all of it", { main: true }]]); hints(s, [], [["B", "Back"], ["A", "Change"]]); }
{ const s = screen("r3-fresh", "R3 Start fresh: the player says what goes", 2, 3);
  title(s, "Start fresh?", "Your choices go back to how they were at first, and the setup begins again.");
  const l = card(s, "What goes", 54, 168, 700, 392, { padding: [18, 14] }); head(l, "Goes back to how it was at first");
  line(l, { kind: "good", text: "Look, controls, sounds and messages", sub: "Always part of it" }); head(l, "Only if you tick it");
  line(l, { icon: "house-simple", text: "Home screen", sub: "Widgets, sizes and the place of each game", tick: false }); line(l, { icon: "folder", text: "Folders you added", sub: "The files in them stay", tick: false }); line(l, { icon: "key", text: "Accounts and keys", sub: "You would have to connect them again", tick: false });
  const r = card(s, "What stays", 778, 168, 448, 392, { padding: [18, 14] }); head(r, "Always stays");
  for (const [i, t] of [["game-controller", "Your games"], ["floppy-disk", "Saves and save states"], ["stack", "Emulators and their settings"], ["image", "Artwork you chose"], ["chart-bar", "Play time"]]) { const x = B(r, "Stays " + t, { width: "fill_container", height: 58, padding: [0, 18], gap: 14, alignItems: "center" }); I(x, i, 26); T(x, t, 20, 800); }
  buttons(s, [["Start fresh", { icon: "arrow-counter-clockwise" }], ["Keep everything", { main: true, on: true }]]); hints(s, [], [["B", "Back"], ["A", "Keep"]]); }
{ const s = screen("e1-nothing", "E1 The games step when nothing is found", 3, 3);
  steps(s, ["Games", "Look", "Buttons", "Accounts"], 0); title(s, "No games yet", "Uchii looked for stores, and for ROM folders on this device and its cards.");
  const c = card(s, "Ways", 54, 168, 700, 396, { padding: [18, 14], gap: 8 });
  line(c, { icon: "steam-logo", text: "Steam is here, without games", sub: "Install one there. It shows up here by itself.", tall: 84 }); line(c, { icon: "folder-plus", text: "Add a folder with ROMs", sub: "Any folder will do, tidy or not", end: "go", on: true, tall: 84 }); line(c, { icon: "cloud", text: "Connect your RomM server", sub: "Its games show up here, to download", end: "go", tall: 84 }); line(c, { icon: "arrows-clockwise", text: "Look again", sub: "For a card you just put in", tall: 84 });
  const r = card(s, "Where it looked", 778, 168, 448, 396, { padding: [18, 14] }); head(r, "Where Uchii looked");
  for (const [t, x] of [["Steam", "No games"], ["Epic Games", "Not found"], ["Heroic", "Not found"], ["Home", "No ROM folder"], ["SD card", "No ROM folder"]]) { const q = B(r, "Looked " + t, { width: "fill_container", height: 58, padding: [0, 18], alignItems: "center" }); T(B(q, "Name " + t, { width: "fill_container" }), t, 19, 800); T(q, x, 18, 700, "$muted"); }
  buttons(s, [["Go on without games", {}]]); hints(s, SKIP, [["RB", "Step"], ["A", "Choose"]]); }

WriteAsset("names.json", JSON.stringify(ids));
Export(Object.values(ids), "png", "./exports", { scale: 1 });
return ids;
