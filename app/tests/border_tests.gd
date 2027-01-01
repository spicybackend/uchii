extends RefCounted
## Checks for the borders around games in RetroArch.

var t: SceneTree
var base := OS.get_user_data_dir() + "/test-borders"


func _init(runner: SceneTree) -> void:
	t = runner


func run() -> void:
	t.wipe(base)
	lists()
	choices()
	drawings()
	fitting()
	settings()
	loaders()
	art_search()
	t.wipe(base)


func lists() -> void:
	var ids := {}
	for system: String in RomSystems.ALL:
		var runs_there: bool = RomSystems.ALL[system].run.any(func(c: String) -> bool: return c.begins_with("ra:"))
		t.eq(Borders.takes(system) and not runs_there, false, system + ": borders only where RetroArch plays")
		for b in Borders.all(system):
			ids[system + " " + b.id] = true
			t.eq(Borders.url(b.id) == "", b.by == "", b.id + ": only what is fetched names its maker")
			t.eq(Borders.url(b.id).contains(" "), false, b.id + " has a proper address")
	t.eq([Borders.takes("nds"), Borders.takes("arcade"), Borders.all("ps2").size()], [false, false, 0], "none where the shape of the picture is not known")
	t.eq([ids.has("gb shell/stone"), ids.has("nes tv/walnut"), ids.has("snes dots/sky"), ids.has("gb tv/walnut")], [true, true, true, false], "shells for handhelds, televisions for the others")


func choices() -> void:
	t.eq(Borders.chosen("gb", "rom:a"), Borders.NONE, "no border to begin with")
	Borders.choose("gb", "", "shell/stone")
	t.eq([Borders.chosen("gb", "rom:a"), Borders.chosen("nes", "rom:b")], ["shell/stone", Borders.NONE], "a system's border is for all its games")
	Borders.choose("gb", "rom:a", Borders.NONE)
	t.eq([Borders.chosen("gb", "rom:a"), Borders.chosen("gb", "rom:c")], [Borders.NONE, "shell/stone"], "one game can go without")
	Borders.choose("gb", "rom:a", "")
	t.eq(Borders.chosen("gb", "rom:a"), "shell/stone", "and follow its system again")
	Borders.choose("gb", "", Borders.NONE)
	t.eq(Prefs.read("borders/for_system"), {}, "none leaves nothing behind")
	Prefs.write("emulators/settings", {"retroarch": "own"})
	t.eq([Borders.is_for("ra:gambatte"), Borders.is_for("ppsspp")], [false, false], "not with the player's own settings, nor in other emulators")
	Prefs.write("emulators/settings", {})


func drawings() -> void:
	for system: String in ["gb", "gba", "gamegear", "psx"]:
		for size: Vector2i in [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1920, 1200), Vector2i(2560, 1600), Vector2i(3440, 1440)]:
			for b in Borders.all(system).filter(func(x: Dictionary) -> bool: return x.by == ""):
				var m := Borders.make(b.id, system, size)
				var good := m != null and m.image.get_size() == size and Rect2i(Vector2i.ZERO, size).encloses(m.window)
				if good:
					for at: Vector2i in [m.window.get_center(), m.window.position + m.window.size / 8]:
						good = good and m.image.get_pixelv(at).a == 0.0
					good = good and m.image.get_pixel(2, size.y / 2).a == 1.0
				t.eq(good, true, "%s for %s at %s" % [b.id, system, size])
	var w := Borders.make("shell/stone", "gb", Vector2i(2560, 1600)).window
	t.eq([w.size.y % 144, w.size.x % 160], [0, 0], "a handheld's pixels stay even")
	t.eq([Borders.make("shell/none", "gb", Vector2i(1280, 800)), Borders.make("nosh01/Nintendo-Game-Boy", "gb", Vector2i(1280, 800)), Borders.make("tv/night", "nds", Vector2i(1280, 800))], [null, null, null], "unknown, not fetched, or not for this system")


## `open` cut out of a 16:9 picture that is red on the left and blue on the right.
func art(open: Rect2i) -> Image:
	var i := Image.create_empty(320, 180, false, Image.FORMAT_RGBA8)
	i.fill(Color.RED)
	i.fill_rect(Rect2i(160, 0, 160, 180), Color.BLUE)
	i.fill_rect(open, Color.TRANSPARENT)
	return i


func fitting() -> void:
	t.eq(Borders.opening(art(Rect2i(40, 0, 240, 180))), Rect2i(40, 0, 240, 180), "the opening of a border")
	t.eq(Borders.opening(art(Rect2i(0, 0, 9, 9))), Rect2i(), "a picture without one")
	var m := Borders._fit(art(Rect2i(40, 0, 240, 180)), 4.0 / 3, Vector2i(640, 400))
	t.eq([m.window, m.image.get_pixel(5, 2), m.image.get_pixel(634, 397)], [Rect2i(80, 20, 480, 360), Color.RED, Color.BLUE], "one with a big opening stays whole, and its sides go on")
	m = Borders._fit(art(Rect2i(110, 45, 100, 90)), 10.0 / 9, Vector2i(640, 400))
	t.eq([m.window, m.image.get_pixel(5, 2)], [Rect2i(209, 100, 222, 200), Color.RED], "around a small one the sides are cut")
	t.eq(Borders._fit(art(Rect2i(158, 88, 4, 4)), 1.5, Vector2i(640, 400)), null, "too small to play in")


func settings() -> void:
	var dir := base + "/retroarch"
	var config := dir + "/config/retroarch/retroarch.cfg"
	var size := Vector2i(640, 400)
	t.put(config, "aspect_ratio_index = \"21\"\nvideo_viewport_bias_x = \"0.300000\"\nmenu_driver = \"ozone\"\n")
	t.eq(Borders.change(config, dir, ""), {}, "without a border nothing is touched")
	var file := Borders.ready(dir, "shell/stone", "gb", size)
	t.eq([file.ends_with("gb shell stone 640x400 v%d uchii.cfg" % Borders.VERSION), FileAccess.file_exists(file.trim_suffix(Borders.MARK) + ".png")], [true, true], "the border is made for the screen")
	var on := Borders.change(config, dir, file)
	var w := Borders.make("shell/stone", "gb", size).window
	t.eq([on.input_overlay, on.aspect_ratio_index, on.custom_viewport_x, on.custom_viewport_height, on.video_viewport_bias_y], [file, "23", str(w.position.x), str(w.size.y), "0.0"], "the game goes into its window")
	# RetroArch ends and keeps it all, with the home folder written short.
	EmulatorFiles.ini(config, {}, {"": RetroArchSetup._quoted(on)})
	EmulatorFiles.ini(config, {}, {"": {"input_overlay": "\"~/x/gb shell stone 640x400 uchii.cfg\""}})
	t.eq(Borders.change(config, dir, file).input_overlay, file, "a second time")
	if not WindowsEmulators.is_here():
		# Another program holds one of them at this start.
		var note := dir + "/before_border.cfg"
		var noted := FileAccess.get_file_as_string(note)
		for held: Array in [[config, file], [note, ""]]:
			FileAccess.set_unix_permissions(held[0], 0)
			t.eq(Borders.change(config, dir, held[1]), {}, "nothing is changed while it cannot be read: " + held[0].get_file())
			FileAccess.set_unix_permissions(held[0], FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER)
		t.eq(FileAccess.get_file_as_string(note), noted, "and what the player had is still known")
	var off := Borders.change(config, dir, "")
	t.eq([off.input_overlay, off.input_overlay_enable, off.aspect_ratio_index, off.video_viewport_bias_x, off.custom_viewport_width], ["", "false", "21", "0.300000", "0"], "without it the player's own settings are back")
	EmulatorFiles.ini(config, {}, {"": RetroArchSetup._quoted(off)})
	t.eq(Borders.change(config, dir, ""), {}, "and then left alone")
	t.eq([Borders.ready(dir, "nosh01/Nintendo-Game-Boy", "gb", size), Borders.ready(dir, Borders.NONE, "gb", size)], ["", ""], "a missing border does not keep a game from starting")


## SteamGridDB that answers when the check says so.
class Slow extends SteamGrid:
	var answer: Callable

	func options(_g: Game, _part: String, done: Callable) -> void:
		done.call([{"url": "a", "thumb": "", "by": ""}, {"url": "b", "thumb": "", "by": ""}])

	func choose(_g: Game, _part: String, _url: String, done: Callable) -> void:
		answer = done


class Deaf extends Web:
	func fetch(_url: String, _done: Callable) -> void:
		pass


func loaders() -> void:
	Accounts.write("steamgriddb", {"key": "made-up"})
	var g := Game.new()
	g.store = "steam"
	g.id = "1"
	g.title = "Made up"
	var grid := Slow.new()
	var art := Art.new()
	art.web = Deaf.new()
	var l := ArtworkLayer.new(g, grid, art)
	var on := func() -> Array: return l._cells.map(func(c: Control) -> bool: return c.get_child(0).has_node("Loader"))
	l.move(Vector2i.RIGHT)
	t.eq(on.call(), [false, false, false], "no loader before a picture is chosen")
	l.press("accept")
	t.eq([on.call(), l._note.text], [[false, true, false], "Fetching it"], "the chosen picture shows a loader")
	l.move(Vector2i.RIGHT)
	t.eq([on.call(), l._note.text], [[false, true, false], "2 of 2"], "it stays there when the player looks at another")
	l.press("page_right")
	t.eq(on.call(), [false, false, false], "not on the banners")
	l.press("page_left")
	t.eq(on.call(), [false, true, false], "and is there again on the covers")
	grid.answer.call(false)
	t.eq([on.call(), l._note.text], [[false, false, false], "That one could not be fetched"], "it goes when that fails")
	l.free()
	grid.free()
	art.web.free()
	art.free()
	Accounts.forget("steamgriddb")


## Answers searches when the check says so.
class Library_ extends Slow:
	var asked: Array[String] = []
	var answers: Array[Callable] = []

	func search(text: String, done: Callable) -> void:
		asked.append(text)
		answers.append(done)


func art_search() -> void:
	var rows := SteamGrid.read_games({"data": [{"id": 12.0, "name": "Made up", "release_date": 1000000000.0}, {"id": 13.0, "name": "Made up 2", "release_date": null}, {"id": "x"}, 5]})
	t.eq([rows, SteamGrid.read_games("nonsense")], [[[12, "Made up", "2001"], [13, "Made up 2", ""]], []], "games by name")
	var grid := Library_.new()
	var s := ArtSearch.new(grid, "Made: Up", false)
	var got := []
	s.chosen.connect(func(id: int, name_: String) -> void: got.append([id, name_]))
	s._ask()
	s.press("options")
	s._ask()
	t.eq([grid.asked, s._words()], [["made: up", "made: u"] as Array[String], "Asking SteamGridDB"], "it asks for what is typed")
	grid.answers[0].call(rows)
	t.eq(s._rows, [], "a late answer to an older name does not count")
	grid.answers[1].call(rows)
	t.eq([s._rows.size(), s._count.text], [2, "2 results"], "the answer to this one does")
	s._at = 1
	s.press("accept")
	t.eq(got, [[13, "Made up 2"]], "the one that was chosen")
	s.press("back")
	s.press("page_left")
	t.eq([s._text, s._rows, s._words()], ["", [], "Type the name of a game"], "all letters gone at once")
	s._type("x")
	s._ask()
	grid.answers[-1].call(null)
	t.eq(s._words(), "SteamGridDB could not be reached", "offline")
	s.free()
	s = ArtSearch.new(grid, "x", true)
	t.eq(s._rows[0][0], 0, "with a choice made there is a way back")
	s.free()

	var g := Game.new()
	g.store = "steam"
	g.id = "1"
	var where := []
	SteamGrid.set_match(g, 13, "Made up 2")
	grid._where(g, func(w: String) -> void: where.append(w))
	SteamGrid.set_match(g, 0, "")
	grid._where(g, func(w: String) -> void: where.append(w))
	t.eq([where, Prefs.read("art/matches")], [["game/13", "steam/1"], {}], "the chosen page is used until it is taken back")
	grid.free()
