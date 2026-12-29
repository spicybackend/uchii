extends RefCounted
## Checks for finding a game's cover by its name. All names are made up.

var t: SceneTree


func _init(runner: SceneTree) -> void:
	t = runner


func run() -> void:
	const PAGE := "<a href=\"../\">../</a>\r\n<a href=\"Paper%20Comet%20%28USA%29.png\">Paper Comet (USA).png</a>  28-Dec-2026  1\r\n<a href=\"Tale%20%26%20Co_%20II.png\">x</a>"
	t.eq(Array(RomCovers.names_in(PAGE)), ["Paper Comet (USA)", "Tale & Co_ II"], "the names on the server's page")
	for pair: Array in [["Sea Tale, The - Part II (USA)", "The Sea Tale: Part 2"], ["Tom _ Jo's Race (Europe)", "Tom & Jos Race"], ["Dr. Moss (Japan)", "Dr Moss"], ["Kōen (Japan)", "Kōen"], ["星の海 (Japan)", "星の海"]]:
		t.eq(RomCovers.short_name(pair[0]), RomCovers.short_name(pair[1]), "%s is %s" % pair)
	t.eq(RomCovers.short_name("Sea Tale 2") == RomCovers.short_name("Sea Tale 3"), false, "but a number counts")
	var names := RomCovers.by_short_name(PackedStringArray(["Paper Comet (Japan)", "Paper Comet (USA) (Demo)", "Paper Comet (Europe) (En,Fr)", "Paper Comet (USA)", "Tiny Rocket (Japan)"]))
	for pair: Array in [["Paper Comet (Europe).sfc", "Paper Comet (Europe) (En,Fr)"], ["Paper Comet (Japan) (Rev 1).sfc", "Paper Comet (Japan)"], ["paper_comet.sfc", "Paper Comet (USA)"], ["Tiny Rocket (USA).sfc", "Tiny Rocket (Japan)"], ["Quiet Harbour.sfc", ""]]:
		var g := Game.new()
		g.path = "/roms/snes/" + pair[0]
		g.title = RomNames.title_of(g.path, "")
		t.eq(RomCovers.best(g, names), pair[1], "the cover for " + pair[0])
	var a := Game.new()
	a.path = "/roms/arcade/pcomet.zip"
	a.title = "Paper Comet"
	t.eq(RomCovers.best(a, names), "Paper Comet (USA)", "an arcade game by its full name")
	var g := Game.new()
	g.store = "rom"
	g.system = "snes"
	g.id = "snes-test"
	var i := Image.create_empty(1000, 700, false, Image.FORMAT_RGB8)
	t.eq([RomCovers._keep(i.save_png_to_buffer(), RomCovers.file_of(g)), RomCovers._keep("Other name.png".to_utf8_buffer(), "user://no.webp")], [true, false], "a picture is kept, anything else not")
	RomCovers.dress([g] as Array[Game])
	t.eq([g.cover, Art.read(g.cover).get_size()], [RomCovers.file_of(g), Vector2i(512, 358)], "smaller, and found again")
	DirAccess.remove_absolute(RomCovers.file_of(g))
