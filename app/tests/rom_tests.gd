extends RefCounted
## Checks for finding ROMs. Every file here is made up and holds no game.

var t: SceneTree
var base := OS.get_user_data_dir() + "/test-roms"
var seen := base + "/seen.json"


func _init(runner: SceneTree) -> void:
	t = runner


func run() -> void:
	systems()
	names()
	clear()
	tidy()
	mixed()
	sheets()
	inside()
	places()
	many()
	clear()


## Links that lead nowhere go too.
func clear() -> void:
	OS.execute("rm", ["-rf", base])


func bytes(path: String, parts: Dictionary, size: int) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var b := PackedByteArray()
	b.resize(size)
	for at: int in parts:
		var what: PackedByteArray = parts[at] if parts[at] is PackedByteArray else parts[at].to_ascii_buffer()
		for i in what.size():
			b[at + i] = what[i]
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(b)
	f.close()


func zip(path: String, files: Array) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var z := ZIPPacker.new()
	z.open(path)
	for name: String in files:
		z.start_file(name)
		z.write_file("x".to_ascii_buffer())
		z.close_file()
	z.close()


## An ISO 9660 disc with only a SYSTEM.CNF. `raw`: with 24 bytes before each sector.
func disc(path: String, system: String, cnf: String, raw := false) -> void:
	var size := 2352 if raw else 2048
	var skip := 24 if raw else 0
	var root := PackedByteArray()
	root.resize(34)
	root.encode_u32(2, 18)
	root.encode_u32(10, 2048)
	var entry := PackedByteArray()
	entry.resize(33)
	entry[0] = 46
	entry.encode_u32(2, 19)
	entry[32] = 12
	entry.append_array("SYSTEM.CNF;1".to_ascii_buffer())
	var parts := {16 * size + skip: PackedByteArray([1]) + "CD001".to_ascii_buffer(), 16 * size + skip + 8: system,
		16 * size + skip + 156: root, 18 * size + skip: entry, 19 * size + skip: cnf}
	if raw:
		parts[0] = PackedByteArray([0, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 0, 0, 2, 0, 2])
	bytes(path, parts, 21 * size)


## `system: title` of every game, sorted.
func found(s: RomScan) -> Array:
	var out := s.games.map(func(g: Game) -> String: return g.system + ": " + g.title)
	out.sort()
	return out


func scan(folders: Array, answers := {}) -> RomScan:
	var all: Array[String] = []
	all.assign(folders)
	return RomScan.scan(all, answers, seen)


func systems() -> void:
	t.eq(["snes", "SNES", "Super Nintendo", "Nintendo - Super Nintendo Entertainment System", "SFC", "ps1", "3DS", "Genesis", "Games"].map(RomSystems.by_folder),
		["snes", "snes", "snes", "snes", "snes", "psx", "n3ds", "megadrive", ""], "folder names")
	t.eq(["gba", "rvz", "iso", "nsp", "md"].map(RomSystems.by_type), ["gba", "", "", "switch", "megadrive"], "types of one system only")
	for id: String in RomSystems.ALL:
		var s: Dictionary = RomSystems.ALL[id]
		t.eq(s.own.all(func(e: String) -> bool: return e in s.types and e not in RomSystems.SHARED and RomSystems.by_type(e) == id), true, id + ": its own types are its own")


func names() -> void:
	for pair: Array in [
		["Sea Tale (USA) (Rev 1) [!]", "Sea Tale"], ["Tale of Rain, The (Europe)", "The Tale of Rain"], ["Tale of Rain, The - Second Sun (USA)", "The Tale of Rain - Second Sun"],
		["blue_moon_hop", "blue moon hop"], ["SLUS_999.99.Night Bus", "Night Bus"], ["(Untitled)", "(Untitled)"], ["Theatre, Thermal", "Theatre, Thermal"]]:
		t.eq(RomNames.clean(pair[0]), pair[1], "title of " + pair[0])
	t.eq(RomNames.title_of("/r/ps2/Night Bus/SLUS-99999 (1.00).iso", "Night Bus"), "Night Bus", "a serial says nothing, the folder does")
	t.eq(RomNames.title_of("/r/wii/Moss Kart [RXXE01]/RXXE01.wbfs", "Moss Kart [RXXE01]"), "Moss Kart", "a Wii number in its own folder")
	t.eq(RomNames.title_of("/r/ps2/SLUS-99999 (1.00).iso", ""), "SLUS-99999", "a serial and nothing else")
	t.eq(["Hop [0100ABCD12340000][v0]", "Hop [0100ABCD12340800][v65536]", "Hop [0100ABCD12341001]", "Hop (Update)", "Hop [DLC pack]", "Updated Hop (USA)"].map(RomNames.is_extra),
		[false, true, true, true, true, false], "updates and add-ons are not games")
	t.eq([RomNames.arcade("SF2") != "", RomNames.arcade("neogeo"), RomNames.arcade("nothing_like_it")], [true, "", null], "arcade names")


func tidy() -> void:
	var r := base + "/tidy/roms"
	for sys: String in ["snes", "gc", "xbox", "pico8"]:
		t.put(r + "/%s/systeminfo.txt" % sys, "x")
		t.put(r + "/%s/metadata.txt" % sys, "x")
	t.put(r + "/snes/Sea Tale (USA).sfc", "")
	t.put(r + "/snes/Sea Tale (Europe).zip", "not a zip")
	t.put(r + "/snes/Hacks/Moon Hop.smc", "")
	t.put(r + "/snes/media/covers/Sea Tale.zip", "")
	t.put(r + "/snes/._Moon Hop.smc", "")
	t.put(r + "/snes/pocket.gba", "")
	t.put(r + "/ps2/Night Bus/SLUS-99999 (1.00).iso", "")
	t.put(r + "/psx/Rain (Disc 1).chd", "")
	t.put(r + "/psx/Rain (Disc 2).chd", "")
	t.put(r + "/arcade/sf2.zip", "")
	t.put(r + "/arcade/neogeo.zip", "")
	t.put(r + "/arcade/mygame.zip", "")
	t.put(r + "/wiiu/Tram [ABCD]/code/tram.rpx", "")
	t.put(r + "/wiiu/Tram [ABCD]/meta/meta.xml", "")
	t.put(r + "/wiiu/mlc01/usr/title/x/code/y.rpx", "")
	t.put(r + "/ps3/Kite/PS3_GAME/USRDIR/EBOOT.BIN", "")
	t.put(r + "/switch/Hop [0100ABCD12340000].nsp", "")
	t.put(r + "/switch/Hop [0100ABCD12340800].nsp", "")
	var s := scan([r])
	t.eq(found(s), ["arcade: Street Fighter II: The World Warrior", "arcade: mygame", "gba: pocket", "ps2: Night Bus", "ps3: Kite", "psx: Rain (Disc 1)", "psx: Rain (Disc 2)",
		"snes: Moon Hop", "snes: Sea Tale (Europe)", "snes: Sea Tale (USA)", "switch: Hop", "wiiu: Tram"], "an EmuDeck folder")
	t.eq(s.unclear, {}, "nothing to ask in tidy folders")
	t.eq(s.games.all(func(g: Game) -> bool: return Game.safe_id(g.id)), true, "ids that can be file names")
	t.eq(found(scan([r + "/snes/Hacks"])), ["snes: Moon Hop"], "a folder picked inside a system's folder")
	var other := base + "/elsewhere"
	t.put(other + "/snes/Moon Hop.smc", "")
	t.eq(scan([other]).games[0].id, s.games.filter(func(g: Game) -> bool: return g.title == "Moon Hop")[0].id, "the same id on another path")
	t.eq(found(scan([other, r + "/snes/Hacks"])).size(), 1, "a copy shows once")
	DirAccess.open(base).create_link(r, base + "/again")
	t.eq(scan([r, base + "/again"]).games.size(), 12, "one card under two paths")


func mixed() -> void:
	var r := base + "/mixed"
	bytes(r + "/a.iso", {0x1C: PackedByteArray([0xC2, 0x33, 0x9F, 0x3D])}, 4096)
	bytes(r + "/b.iso", {0x18: PackedByteArray([0x5D, 0x1C, 0x9E, 0xA3])}, 4096)
	bytes(r + "/c.rvz", {0x58 + 0x18: PackedByteArray([0x5D, 0x1C, 0x9E, 0xA3])}, 4096)
	disc(r + "/d.iso", "PLAYSTATION", "BOOT2 = cdrom0:\\SLUS_999.99;1")
	disc(r + "/e.iso", "PLAYSTATION", "BOOT = cdrom:\\SLUS_999.98;1", true)
	disc(r + "/f.iso", "PSP GAME", "")
	bytes(r + "/g.bin", {0x100: "SEGA MEGA DRIVE "}, 4096)
	bytes(r + "/h.bin", {0x100: "SEGA 32X        "}, 4096)
	bytes(r + "/i.iso", {0: "SEGA SEGASATURN "}, 4096)
	zip(r + "/j.zip", ["readme.txt", "Pocket.gbc"])
	zip(r + "/holiday photos.zip", ["1.jpg"])
	t.put(r + "/k.nds", "")
	t.put(r + "/letter.pdf", "")
	t.put(r + "/odd/l.chd", "")
	t.put(r + "/odd/m.7z", "")
	var s := scan([r])
	t.eq(found(s), ["gbc: j", "gc: a", "megadrive: g", "nds: k", "ps2: d", "psp: f", "psx: e", "saturn: i", "sega32x: h", "wii: b", "wii: c"], "a mixed folder, by what is inside")
	t.eq(s.unclear, {RomPlaces.real(r + "/odd"): ["l.chd", "m.7z"]}, "what does not say is asked")
	t.eq(found(scan([r], {r + "/odd": "psx"})).filter(func(x: String) -> bool: return x.begins_with("psx")), ["psx: e", "psx: l", "psx: m"], "one answer for the folder")
	s = scan([r], {r + "/odd": RomScan.NOTHING})
	t.eq([s.unclear, s.games.size()], [{}, 11], "or none of them is a game")
	t.eq(scan([r], {r: "nonsense", 3: 4}).unclear.size(), 1, "answers that make no sense")
	for name: String in ["One", "Two", "Three"]:
		t.put(base + "/each/%s/%s.chd" % [name, name], "")
	t.eq(scan([base + "/each"]).unclear.keys(), [RomPlaces.real(base + "/each")], "a folder per game is one question")
	bytes(r + "/cut.iso", {0x8001: "CD001"}, 0x8010)
	t.eq(RomSniff.system_of(r + "/cut.iso"), "", "a disc cut short")


func sheets() -> void:
	var r := base + "/sheets/psx"
	t.put(r + "/A.cue", "FILE \"A (Track 1).BIN\" BINARY\n  TRACK 01 MODE2/2352\nFILE \"A (Track 2).bin\" BINARY\n")
	t.put(r + "/A (Track 1).bin", "")
	t.put(r + "/A (Track 2).bin", "")
	t.put(r + "/B.m3u", "#EXTM3U\nB (Disc 1).cue|One\n.\\B (Disc 2).cue\n")
	for n in 2:
		t.put(r + "/B (Disc %d).cue" % (n + 1), "FILE b%d.bin BINARY" % n)
		t.put(r + "/b%d.bin" % n, "")
	t.put(r + "/C.ccd", "")
	t.put(r + "/C.img", "")
	t.put(r + "/C.sub", "")
	t.put(r + "/alone.bin", "")
	t.put(base + "/sheets/dc/D/disc.gdi", "3\n1 0 4 2352 track01.bin 0\n2 756 0 2352 \"track 02.raw\" 0\n")
	t.put(base + "/sheets/dc/D/track01.bin", "")
	t.eq(found(scan([base + "/sheets"])), ["dreamcast: D", "psx: A", "psx: B", "psx: C", "psx: alone"], "a sheet stands for its files")
	t.eq(RomFiles.parts_of(base + "/sheets/dc/D/disc.gdi").map(func(p: String) -> String: return p.get_file()), ["track01.bin", "track 02.raw"], "the files of a gdi")


func inside() -> void:
	disc(base + "/cd/x.bin", "PLAYSTATION", "BOOT = cdrom:\\X;1", true)
	t.put(base + "/cd/x.cue", "FILE \"x.bin\" BINARY")
	t.put(base + "/cd/list.m3u", "list.m3u\n")
	t.eq(RomSniff.system_of(base + "/cd/x.cue"), "psx", "a sheet is known by its first file")
	t.eq(RomSniff.system_of(base + "/cd/list.m3u"), "", "a list that names itself")


func places() -> void:
	var home := base + "/home"
	var card := base + "/card"
	for d: String in [home + "/ROMs", home + "/retrodeck/roms", card + "/Emulation/ROMS", card + "/Emulation/bios", home + "/Pictures"]:
		DirAccess.make_dir_recursive_absolute(d)
	DirAccess.open(base).create_link(card, base + "/mmcblk0p1")
	var from: Array[String] = [home, card, base + "/mmcblk0p1", base + "/gone"]
	t.eq(RomPlaces.find(RomPlaces.GAMES, from), [home + "/retrodeck/roms", home + "/ROMs", card + "/Emulation/ROMS"], "found by itself, each once")
	t.eq(RomPlaces.find(RomPlaces.BIOS, from), [card + "/Emulation/bios"], "and the BIOS folder")
	t.eq(RomPlaces.real(base + "/mmcblk0p1/Emulation"), RomPlaces.real(card + "/Emulation"), "links are followed")
	var d := DirAccess.open(base)
	d.create_link("loop_b", base + "/loop_a")
	d.create_link("loop_a", base + "/loop_b")
	t.eq(RomPlaces.real(base + "/loop_a") != "", true, "links that go round in a circle end")
	var was := [Prefs.read("roms/folders"), Prefs.read("roms/left_out")]
	OS.set_environment("UCHII_ROM_BASES", home)
	Prefs.write("roms/folders", [])
	Prefs.write("roms/left_out", [])
	RomPlaces.add("roms", card + "/Emulation/ROMS")
	RomPlaces.add("roms", base + "/mmcblk0p1/Emulation/ROMS")
	t.eq(RomPlaces.games(), [card + "/Emulation/ROMS", home + "/retrodeck/roms", home + "/ROMs"], "added once, whatever the path")
	RomPlaces.remove("roms", home + "/ROMs")
	RomPlaces.remove("roms", card + "/Emulation/ROMS")
	t.eq(RomPlaces.games(), [home + "/retrodeck/roms"], "one found by itself can be taken out")
	RomPlaces.add("roms", home + "/ROMs")
	t.eq(RomPlaces.games().size(), 2, "and brought back")
	OS.unset_environment("UCHII_ROM_BASES")
	Prefs.write("roms/folders", was[0])
	Prefs.write("roms/left_out", was[1])


func many() -> void:
	var r := base + "/many/snes"
	DirAccess.make_dir_recursive_absolute(r)
	for i in 4000:
		FileAccess.open(r + "/Game Number %d (USA) (Rev %d).sfc" % [i, i % 3], FileAccess.WRITE)
	var at := Time.get_ticks_msec()
	var n := scan([base + "/many"]).games.size()
	var took := Time.get_ticks_msec() - at
	print("4000 ROMs in %d ms" % took)
	t.eq([n, took < 2000], [4000, true], "thousands of files, quickly")
