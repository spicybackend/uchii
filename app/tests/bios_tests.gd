extends RefCounted
## Checks for finding BIOS files, with made-up files and a made-up list.

var t: SceneTree
var base := OS.get_user_data_dir() + "/test-bios"


func _init(runner: SceneTree) -> void:
	t = runner


func run() -> void:
	OS.execute("rm", ["-rf", base])
	t.eq([Bios.list().size() > 100, Bios.list().all(func(e: Bios.Entry) -> bool: return e.md5.length() == 32 and e.size > 0 and RomSystems.ALL.has(e.system))], [true, true], "the list that ships")
	t.eq(Bios.NEEDS.keys().all(func(s: String) -> bool: return Bios.list().any(func(e: Bios.Entry) -> bool: return e.system == s)), true, "every need is in the list")
	for s: String in Bios.NEEDS:
		for names: Array in Bios.NEEDS[s].get("regions", {"": Bios.NEEDS[s].get("any", [])}).values():
			for n: String in names:
				t.eq(Bios.list().any(func(e: Bios.Entry) -> bool: return e.system == s and e.name == n), true, "%s knows %s" % [s, n])
	var all := Bios.list()
	var have := {}
	for e in all:
		if e.name in ["ps2-0100j-20000117.bin", "ps2-0160a-20020207.bin", "ps2-0200e-20040614.bin", "ps2-0220ad-20050620.bin"]:
			have[e.md5] = "/made/up"
	for pair: Array in [["Game (USA).iso", "0160a"], ["Game (Europe) (En,Fr).chd", "0200e"], ["Game (Japan).iso", "0100j"], ["Game.iso", "0200e"], ["Game (Korea).iso", "0200e"]]:
		t.eq(Bios.for_ps2(pair[0], all, have).substr(4, 5), pair[1], "the PS2 BIOS for " + pair[0])
	t.eq(Bios.for_ps2("Game.iso", all, {}), "", "no PS2 BIOS")
	var lines := ["# note"]
	for one: Array in [["ps2", "one.bin", "made up one"], ["segacd", "bios_CD_J.bin", "made up Japan"], ["segacd", "bios_CD_E.bin", "made up Europe"], ["dreamcast", "dc/dc_boot.bin", "dream"], ["dreamcast", "dc/boot.bin", "dream"]]:
		lines.append("%s\t%s\t%d\t%s" % [one[0], one[1], one[2].length(), one[2].md5_text()])
	t.put(base + "/list.tsv", "\n".join(lines) + "\n")
	var known := Bios.list(base + "/list.tsv")
	var mine := base + "/mine"
	t.put(mine + "/some/where/odd name.rom", "made up one")
	t.put(mine + "/one.bin", "made up 0ne")
	t.put(mine + "/jp.bin", "made up Japan")
	t.put(mine + "/deep/DREAM", "dream")
	t.put(mine + "/big.iso", "x".repeat(5000))
	DirAccess.open(base).create_link(mine, mine + "/round")
	var look := func() -> Dictionary: return Bios.find([mine] as Array[String], known, base + "/seen.json")
	var found: Dictionary = look.call()
	t.eq(found.size(), 3, "by checksum, not by name")
	t.eq(found["made up one".md5_text()], mine + "/some/where/odd name.rom", "whatever it is called")
	var noted: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base + "/seen.json"))
	t.eq([noted.size(), noted.has(mine + "/big.iso")], [4, false], "only files of a known size are read")
	noted[mine + "/one.bin"][1] = "made up one".md5_text()
	t.put(base + "/seen.json", JSON.stringify(noted))
	t.eq(look.call().size(), 3, "a result is remembered while the file is the same")
	t.eq([Bios.status("ps2", known, found), Bios.status("ps2", known, {}), Bios.status("snes", known, {})], [["ready", "BIOS found"], ["missing", "Needs a BIOS file"], null], "ready or missing")
	t.eq(Bios.status("segacd", known, found), ["some", "No BIOS yet for games from America and Europe"], "by region")
	t.eq([Bios.can_start("ps2", known, {}), Bios.can_start("psx", known, {}), Bios.can_start("ps2", known, found)], [false, true, true], "what can start")
	var to := base + "/for emulator"
	t.eq(Bios.link(["dreamcast", "ps2"], known, found, to), 3, "links under the names it looks for")
	t.eq([FileAccess.get_file_as_string(to + "/dc/boot.bin"), FileAccess.get_file_as_string(to + "/one.bin"), FileAccess.file_exists(to + "/bios_CD_J.bin")], ["dream", "made up one", false], "they work, and only for its systems")
	t.put(to + "/dc/nvmem.bin", "the emulator's own")
	t.eq(Bios.link(["dreamcast"], known, {}, to), 0, "gone when the file is gone")
	t.eq([DirAccess.open(to).is_link(to + "/dc/boot.bin"), FileAccess.file_exists(to + "/dc/nvmem.bin"), FileAccess.file_exists(mine + "/deep/DREAM")], [false, true, true], "nothing else is touched")
	t.eq(Bios.find([base + "/none"] as Array[String], known, base + "/seen2.json"), {}, "no folder")
	OS.execute("rm", ["-rf", base])
