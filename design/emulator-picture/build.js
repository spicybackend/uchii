const U = new Function("Insert", ReadAsset("ui.js"))(Insert);
const P = new Function("Insert", "T", "I", "B", "glyph", "shadow", ReadAsset("panel.js"))(Insert, U.T, U.I, U.B, U.glyph, U.shadow);
const pg = Pages()[0].id;
Get(pg, (n, c) => { if (c.depth === 1) { c.skipChildren(); Delete(n.id); } });
const at = (i) => [(i % 3) * 1360, Math.floor(i / 3) * 900];
const ids = {};
const turn = (icon, text, value, on) => ({ icon, text, value, on, kind: "turn" });
const reset = { icon: "arrow-counter-clockwise", text: "Back to the usual picture" };
const forAll = (v) => turn("stack", "Use for", v || "This game");
const menu = (n) => ({ icon: "list", text: n + " menu", value: "All settings", kind: "go" });

{ const [x, y] = at(0); const s = P.frame(pg, "1 Quick settings, the new row", x, y, "ollie-outlaws", false); const c = P.card(s, "Quick settings", "82%"); const h = 41;
  P.bar(c, "speaker-high", "Volume", .8, h); P.bar(c, "sun-dim", "Brightness", .58, h); P.line(c);
  P.line1(c, { icon: "monitor", text: "Picture", value: "3x, scanlines", on: true, kind: "go" }, h);
  P.line1(c, { icon: "floppy-disk", text: "Save state" }, h); P.line1(c, { icon: "clock-counter-clockwise", text: "Load state" }, h);
  P.line(c);
  P.line1(c, { icon: "moon-stars", text: "Sleep" }, h); P.line1(c, { icon: "floppy-disk", text: "Save and close" }, h); P.line1(c, { icon: "x-circle", text: "Close without saving" }, h);
  P.foot(s, [["B", "Close"], ["A", "Open"]]); ids["1-quick-settings"] = s; }

const pages = [
  ["2-pcsx2", "2 PCSX2, PlayStation 2", { art: "ollie-outlaws", emulator: "PCSX2", now: [turn("arrows-out", "Resolution", "3x, 1080p", true), turn("frame-corners", "Shape", "4:3"), turn("television-simple", "Screen effect", "Scanlines"), turn("film-strip", "Flicker fix", "Automatic")], end: [menu("PCSX2"), forAll(), reset], says: "3x is sharper than the PlayStation 2 was. If the game slows down, go one lower." }],
  ["3-dolphin", "3 Dolphin, GameCube and Wii", { art: "rattlecap-racers", crop: [.44, .96], emulator: "Dolphin", dark: true, now: [turn("arrows-out", "Resolution", "2x, 720p", true), turn("frame-corners", "Shape", "Automatic")], later: [turn("drop-half", "Smooth edges", "Off"), turn("television-simple", "Screen effect", "None")], end: [forAll(), reset], says: "2x is twice as sharp as the console was. If the game slows down, go one lower." }],
  ["4-retroarch", "4 RetroArch, older consoles", { art: "fuse-fox", crop: [.42, .94], emulator: "RetroArch", now: [turn("television-simple", "Screen effect", "Old TV", true)], later: [turn("frame-corners", "Shape", "As the console"), turn("grid-four", "Whole pixels only", "Off")], end: [menu("RetroArch"), forAll("All Mega Drive games"), reset], says: "None, Smooth, Handheld screen or Old TV. It changes while you look." }],
  ["5-ppsspp", "5 PPSSPP, PSP", { art: "tengu-fist", crop: [.46, .98], emulator: "PPSSPP", dark: true, now: [], later: [turn("arrows-out", "Resolution", "3x, 816p", true), turn("television-simple", "Screen effect", "None"), turn("sparkle", "Smoother textures", "Off")], end: [Object.assign(menu("PPSSPP"), {}), forAll(), reset], says: "To change these right away, open the PPSSPP menu and choose Settings." }],
  ["6-melonds", "6 melonDS, Nintendo DS", { art: "pivot-pup", crop: [.44, .96], emulator: "melonDS", now: [turn("arrows-down-up", "Large screen", "Top", true), turn("swap", "Screens", "Top first")], later: [turn("squares-four", "Layout", "Above each other"), turn("arrows-out", "Resolution", "2x")], end: [forAll(), reset], says: "Swap the large screen when a game moves to the other one." }],
  ["7-azahar", "7 Azahar, Nintendo 3DS", { art: "foldborough", crop: [.46, .98], emulator: "Azahar", now: [turn("squares-four", "Layout", "One large", true), turn("arrows-down-up", "Large screen", "Top")], later: [turn("arrows-out", "Resolution", "3x, 720p"), turn("sparkle", "Smoother textures", "Off")], end: [forAll(), reset], says: "Layouts: above each other, one screen, one large, side by side." }],
  ["8-cemu", "8 Cemu, Wii U", { art: "mudlark-acres", crop: [.46, .98], emulator: "Cemu", dark: true, now: [], later: [turn("frame-corners", "Shape", "As the console", true), turn("drop-half", "Scaling", "Smooth")], end: [forAll("All Wii U games"), reset], says: "Cemu takes no changes while a game runs. Its resolution comes from graphic packs, which you set up in Cemu." }],
];
pages.forEach((q, i) => { const [x, y] = at(i + 1); ids[q[0]] = P.page(pg, q[1], x, y, q[2]); });

{ const [x, y] = at(8); const s = P.frame(pg, "9 Something waits for a new start", x, y, "the-hush-ward", false, [.46, .98]); const c = P.card(s, "Picture", "RetroArch", true);
  P.line1(c, turn("television-simple", "Screen effect", "None"), 52); P.line(c); P.part(c, "From the next start");
  P.line1(c, turn("arrows-out", "Resolution", "4x"), 52); P.line1(c, turn("frame-corners", "Shape", "As the console"), 52);
  P.line1(c, { icon: "arrows-clockwise", text: "Save and start again now", on: true }, 52); P.line(c); P.line1(c, forAll(), 52); P.line1(c, reset, 52);
  P.says(c, "Uchii saves your place, starts the game again with the new picture, and goes on there.");
  P.foot(s, [["B", "Back"], ["A", "Start again"]]); ids["9-start-again"] = s; }
{ const [x, y] = at(9); const s = P.frame(pg, "10 Quick settings, the fullest", x, y, "fuse-fox", false, [.42, .94]); const c = P.card(s, "Quick settings", "82%"); const h = 38;
  P.bar(c, "speaker-high", "Volume", .8, h); P.bar(c, "sun-dim", "Brightness", .58, h); P.line(c);
  P.line1(c, { icon: "stack", text: "Save slot", value: "3", kind: "turn" }, h); P.line1(c, { icon: "floppy-disk", text: "Save state" }, h);
  P.line1(c, { icon: "clock-counter-clockwise", text: "Load state", value: "12 min ago" }, h); P.line1(c, { icon: "fast-forward", text: "Fast forward", value: "Off" }, h);
  P.line1(c, { icon: "arrow-counter-clockwise", text: "Restart game" }, h);
  P.line1(c, { icon: "monitor", text: "Picture", value: "Old TV", on: true, kind: "go" }, h); P.line(c);
  P.line1(c, { icon: "moon-stars", text: "Sleep" }, h); P.line1(c, { icon: "floppy-disk", text: "Save and close" }, h); P.line1(c, { icon: "x-circle", text: "Close without saving" }, h);
  P.foot(s, [["B", "Close"], ["A", "Open"]]); ids["10-fullest"] = s; }
WriteAsset("names.json", JSON.stringify(ids));
Export(Object.values(ids), "png", "./exports", { scale: 1 });
