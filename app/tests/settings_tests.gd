extends RefCounted
## Checks for the settings page: which groups and rows there are, how the
## player moves in it, what each reset does, and that every setting has a place.

var t: SceneTree
var base := OS.get_user_data_dir() + "/test-settings"
var tools := SettingsTools.new()
var did := []


func _init(runner: SceneTree) -> void:
	t = runner


func run() -> void:
	t.wipe(base)
	every_preference()
	clock()
	day_times()
	rows()
	sources()
	hidden_places()
	groups()
	home()
	resets()
	help()
	await page()
	await touch()
	await paper()
	_clean()
	SettingsPage.last_group = ""
	SettingsPage.last_rows.clear()
	t.wipe(base)


func _clean() -> void:
	SettingsReset.run(SettingsReset.ALL)


## A new setting that nobody can reach, reset or explain is a mistake.
func every_preference() -> void:
	for key: String in Prefs.DEFAULTS:
		t.eq([key in SettingsReset.ALL, SettingsReset.STAYS.has(key)].count(true), 1, key + " goes back with a reset, or is said to stay")
	for key: String in SettingsReset.ALL + SettingsReset.STAYS.keys():
		t.eq(Prefs.DEFAULTS.has(key), true, key + " is a setting")
	# Every setting that goes back is changed somewhere in these files.
	var code := ""
	for f: String in ["settings/look_settings", "settings/home_settings", "settings/game_settings", "settings/emulated_settings", "settings/control_settings", "settings/sound_settings", "settings/help_settings", "accent_layer", "buttons_page", "library", "new_version", "system_status", "day_times", "themes", "reports", "roms/rom_resume", "roms/kept_state", "roms/fast_speed", "roms/shortcuts", "roms/speed_up", "roms/wii_controls", "romm/romm_library", "romm/romm_saves", "romm/romm_send", "roms/cover_shape", "extra_buttons", "panel_hold", "uchii_button", "message_kinds", "roms/achievement_popups", "roms/game_pause"]:
		code += FileAccess.get_file_as_string("res://src/%s.gd" % f)
	for key: String in SettingsReset.ALL:
		var last := key.get_slice("/", 1)
		t.eq(code.contains('"%s"' % key) or (key.begins_with("theme_") and code.contains('"%s"' % last)), true, key + " can be reached")


func clock() -> void:
	var at := func(h: int, m: int) -> Dictionary: return {"hour": h, "minute": m}
	var some := [at.call(0, 5), at.call(9, 30), at.call(12, 0), at.call(19, 5)]
	t.eq(some.map(SystemStatus.clock), ["12:05 am", "9:30 am", "12:00 pm", "7:05 pm"], "12 hours, as it always was")
	t.eq(some.map(SystemStatus.digits), ["12:05", "9:30", "12:00", "7:05"], "and on the widget")
	Prefs.write(SystemStatus.PREF, true)
	t.eq(some.map(SystemStatus.clock), ["00:05", "09:30", "12:00", "19:05"], "24 hours")
	t.eq(some.map(SystemStatus.digits), ["00:05", "09:30", "12:00", "19:05"], "on the widget too")
	t.eq(Activity.when(19 * 3600, 20 * 3600, 0), "19:00", "and in Activity")
	Prefs.remove(SystemStatus.PREF)


## Light and dark by the time of day, at the times the player set.
func day_times() -> void:
	var dark := func(h: int, m := 0) -> bool: return DayTimes.is_dark({"hour": h, "minute": m})
	var look := LookSettings.new(tools)
	_clean()
	t.eq([dark.call(6, 59), dark.call(7), dark.call(18, 59), dark.call(19), dark.call(0)], [true, false, false, true, true], "7 to 7 at first, as it always was")
	t.eq([_find(look.rows(), "dark_from").value, _find(look.rows(), "light_from").value], ["7:00 pm", "7:00 am"], "both times are on the page")
	_find(look.rows(), "dark_from").turn(1)
	_find(look.rows(), "light_from").turn(-1)
	t.eq([DayTimes.both(), dark.call(19, 29), dark.call(19, 30), dark.call(6, 29), dark.call(6, 30)], [[1170, 390] as Array[int], false, true, true, false], "half an hour later and earlier, to the minute")
	Prefs.write(SystemStatus.PREF, true)
	t.eq(_find(look.rows(), "dark_from").value, "19:30", "written as the clock is")
	# Someone who is up at night: dark from 1 to 9, and light over midnight.
	DayTimes.set_to(DayTimes.DARK, 60)
	DayTimes.set_to(DayTimes.LIGHT, 540)
	t.eq([dark.call(0, 59), dark.call(1), dark.call(8, 59), dark.call(9), dark.call(23)], [false, true, true, false, false], "dark can begin after midnight")
	DayTimes.set_to(DayTimes.LIGHT, 30)
	_find(look.rows(), "dark_from").turn(-1)
	t.eq(DayTimes.both(), [0, 30] as Array[int], "it steps over the time of the other one")
	_find(look.rows(), "dark_from").turn(-1)
	t.eq([DayTimes.both()[0], dark.call(23, 30), dark.call(23, 29)], [1410, true, false], "and goes round at midnight")
	for odd: Array in [[600, 600], [600, 610]]:
		DayTimes.set_to(DayTimes.DARK, odd[0])
		DayTimes.set_to(DayTimes.LIGHT, odd[1])
		t.eq(DayTimes.both(), [1140, 420] as Array[int], "twice the same time in the file is no choice")
	DayTimes.set_to(DayTimes.DARK, -45)
	t.eq([DayTimes.both()[0], _find(look.rows(), "dark_from").value], [1380, "23:00"], "an odd time in the file still has its place in the row")
	Themes.write("mode", "dark")
	t.eq([_find(look.rows(), "dark_from"), _find(look.rows(), "light_from"), Themes.wants_dark()], [null, null, true], "always dark has no times")
	SettingsReset.run(SettingsReset.LOOK)
	t.eq([DayTimes.both(), Themes.read("mode")], [[1140, 420] as Array[int], "auto"], "Reset look takes them back")


func rows() -> void:
	did.clear()
	var say := func(what: Variant = "act") -> void: did.append(what)
	var choice := SettingRow.choice("c", "clock", "C", ["a", "b", "c"], 0, say)
	t.eq([choice.value, choice.turn(-1), choice.turn(1), did], ["a", true, true, [2, 1]], "a value goes round both ways")
	choice.press()
	t.eq(did[-1], 1, "A goes to the next one")
	var others: Array[SettingRow] = [SettingRow.toggle("s", "clock", "S", true, say.bind("act")), SettingRow.page("p", "clock", "P", "", say.bind("act")), SettingRow.action("a", "clock", "A", "", say.bind("act")), SettingRow.fact("f", "clock", "F", "1")]
	did.clear()
	t.eq(others.map(func(r: SettingRow) -> bool: return r.turn(1)), [false, false, false, false], "left and right change no other row")
	t.eq(others.map(func(r: SettingRow) -> String: return r.does()), ["Turn off", "Open", "Choose", ""], "what A does")
	for r in others:
		r.press()
	t.eq([did.size(), SettingRow.choice("c", "clock", "C", ["a", "b"], 9, say).value], [3, "b"], "a fact does nothing; an odd number is the last choice")


func _game(source: String, id: String, title: String, played := 0) -> Game:
	var g := Game.new()
	g.store = source
	g.id = id
	g.title = title
	g.last_played = played
	return g


## Each store can be hidden, and what is hidden is only not shown.
func sources() -> void:
	var steam: Array[Game] = [_game("steam", "1", "Moss", 5), _game("steam", "2", "Fern", 9)]
	var heroic: Array[Game] = [_game("epic", "Quail", "Quail", 7)]
	var epic: Array[Game] = [_game("epic", "Quail", "Quail", 7), _game("epic", "Lark", "Lark", 1)]
	var all := {"steam": steam, "heroic": heroic, "epic": epic}
	var titles := func(without: Array) -> Array: return GameLibrary.shown(all, without).map(func(g: Game) -> String: return g.title)
	t.eq(titles.call([]), ["Fern", "Quail", "Moss", "Lark"], "everything, a game in two launchers once")
	t.eq(titles.call(["steam"]), ["Quail", "Lark"], "without Steam")
	t.eq(titles.call(["heroic"]), ["Fern", "Quail", "Moss", "Lark"], "a game that Epic's launcher has too stays")
	t.eq(titles.call(["epic"]), ["Fern", "Quail", "Moss"], "and the other way round")
	t.eq(titles.call(["steam", "heroic", "epic"]), [], "the last one can be hidden too")
	t.eq([titles.call([]), all.steam.size()], [["Fern", "Quail", "Moss", "Lark"], 2], "nothing was lost by looking")
	t.eq(GameLibrary.shown({}, []).size(), 0, "no stores")
	var xbox: Array[Game] = [_game("xbox", "Made.Up_1", "Heron", 8)]
	all.xbox = xbox
	t.eq([titles.call([]), titles.call(["xbox"])], [["Fern", "Heron", "Quail", "Moss", "Lark"], ["Fern", "Quail", "Moss", "Lark"]], "the Xbox app is a store like the others")
	t.eq(GameLibrary.SOURCES.keys().filter(func(s: String) -> bool: return not GameSettings.ICONS.has(s)), [], "each store has its icon in the settings")
	# Most players have only some of the stores. A plain [] would stop Uchii
	# at the start here, as what takes the games wants a list of games.
	for source: String in GameLibrary.SOURCES:
		var none := GameLibrary.games_of({}, source)
		t.eq([none.size(), none.get_typed_script() == Game], [0, true], "without %s it is still a list of games" % source)
	GameLibrary.hide("steam", true)
	GameLibrary.hide("steam", true)
	GameLibrary.hide("epic", true)
	t.eq(GameLibrary.hidden(), ["steam", "epic"], "kept once each")
	GameLibrary.hide("steam", false)
	t.eq([GameLibrary.is_hidden("steam"), GameLibrary.is_hidden("epic")], [false, true], "one is shown again")
	Prefs.remove(GameLibrary.HIDDEN)
	t.eq(GameLibrary.is_hidden("epic"), false, "at first none is hidden")
	# New games of a hidden store are no news.
	var a := Activity.new()
	var l := GameLooks.new(a)
	l.is_hidden = func(g: Game) -> bool: return g.store == "steam"
	l.done("stores", [] as Array[Game])
	l.done("stores", steam)
	t.eq(a.earlier.size(), 0, "nobody is told about a game that is hidden")
	l.done("stores", steam + heroic)
	t.eq(a.earlier.map(func(p: Activity.Past) -> String: return p.title), ["One new game"], "about others they are")
	a.free()


## A game that comes while others are hidden does not take one of their places.
func hidden_places() -> void:
	var none: Array[HomeWidget] = []
	var at := {"a": Vector2i(0, 0), "b": Vector2i(0, 1), "c": Vector2i(1, 0)}
	var flow: Array[int] = []
	var cell := func(l: HomeLayout, n: int) -> Vector2i: return l.find(HomeLayout.GAME, n).rect.position
	var gone := HomeLayout.arrange(["a", "new"] as Array[String], none, 2, 5, at, flow)
	t.eq(cell.call(gone, 1), Vector2i(1, 1), "nor that of one that is not here now")
	var hidden := HomeLayout.arrange(["a", "new"] as Array[String], none, 2, 5, at, flow, null, ["b", "c"])
	t.eq(cell.call(hidden, 1), Vector2i(1, 1), "nor that of a hidden one")
	consoles_later()
	removed_many()


## The stores are read before the ROMs. A game installed since the last time
## must not get the place of a console that is found a moment later.
func consoles_later() -> void:
	for rows: int in [1, 2, 3]:
		var g := PocketGrid.new(Art.new())
		g.size = Vector2(1280, 330)
		g.rows = rows
		var old: Array[Game] = []
		for i in 4:
			old.append(t.game("steam", str(i)))
		var consoles: Array[Game] = []
		for i in RomSystems.ALL.size():
			consoles.append(t.game("system", RomSystems.ALL.keys()[i]))
		g.games = old + consoles
		g.rebuild()
		g.places.keep(rows, g.places_now())
		g.places = HomePlaces.read(g.places.write())
		var was: Dictionary = g.places.of(rows).duplicate()
		var new: Game = t.game("steam", "new")
		g.games = old + ([new] as Array[Game])
		g.rebuild()
		g.places.add_new(rows, g.places_now())
		g.games = old + consoles + ([new] as Array[Game])
		g.rebuild()
		g.places.add_new(rows, g.places_now())
		var now := g.places_now()
		t.eq(was.keys().filter(func(k: String) -> bool: return now[k] != was[k]), [], "%d rows: no console moves for a new game" % rows)
		t.eq([HomeLayout.before(now[consoles[-1].key()], now[new.key()]), g.places._gone], [true, {}], "which goes after the last of them")
		g.art.free()
		g.free()


## Their places stay noted, but they do not push new games ever further away.
func removed_many() -> void:
	var none: Array[HomeWidget] = []
	var p := HomePlaces.new()
	var at := {}
	for i in 100:
		at["g%02d" % i] = Vector2i(i / 2, i % 2)
	p.keep(2, at)
	var here := {"g00": at.g00, "g01": at.g01}
	t.eq(p.expected(2, "2027-01-01").size(), 100, "places of an older version are all kept free")
	t.eq([p.add_new(2, here, "2027-01-01"), p.add_new(2, here, "2027-01-01"), p.add_new(2, here, "2027-01-02")], [false, true, false], "missed twice is noted, and only once")
	var place := func(names: Array, today: String) -> Vector2i:
		var all: Array[String] = []
		all.assign(names)
		var l := HomeLayout.arrange(all, none, 2, 5, p.of(2), [] as Array[int], null, p.expected(2, today))
		return l.find(HomeLayout.GAME, all.size() - 1).rect.position
	t.eq(place.call(["g00", "g01", "new"], "2027-01-01"), Vector2i(50, 0), "on that day it may be a card that is out")
	p = HomePlaces.read(p.write())
	t.eq(place.call(["g00", "g01", "new"], "2027-01-02"), Vector2i(1, 0), "later a new game comes right after the last one")
	p.add_new(2, here.merged({"new": Vector2i(1, 0)}), "2027-01-02")
	t.eq(place.call(["g00", "g01", "new", "two"], "2027-01-02"), Vector2i(1, 1), "and the next one after that")
	t.eq([p.of(2).size(), at.keys().all(func(k: String) -> bool: return p.of(2)[k] == at[k])], [101, true], "no noted place changed")
	p.add_new(2, at.merged({"new": Vector2i(1, 0)}), "2027-01-03")
	t.eq(p._gone, {}, "those that are back count again")
	# Ten of them: one screen of five columns.
	p = HomePlaces.new()
	p.keep(2, at)
	here = {}
	for i in 90:
		here["g%02d" % i] = at["g%02d" % i]
	for day: String in ["2027-01-01", "2027-01-01"]:
		p.add_new(2, here, day)
	t.eq(place.call(here.keys() + ["new"], "2027-02-01"), Vector2i(50, 0), "one screen of them is kept free for good")
	p.start_over(2, here, [])
	t.eq([p.write().gone, p.of(2).size()], [{}, 90], "filling the empty spaces forgets them")


func _find(all: Array[SettingRow], id: String) -> SettingRow:
	for r in all:
		if r.id == id:
			return r
	return null


func groups() -> void:
	tools.sources = func() -> Dictionary: return {"steam": 12, "epic": 1}
	tools.accounts = func(service: String) -> void: did.append(service)
	tools.sources_changed = func() -> void: did.append("sources")
	var games := GameSettings.new(tools, RommLibrary.new())
	var all := games.rows()
	t.eq(["steam", "epic", "heroic"].map(func(s: String) -> Array: return [_find(all, s).kind, _find(all, s).value, _find(all, s).on]), [
		[SettingRow.Kind.SWITCH, "12 games", true], [SettingRow.Kind.SWITCH, "1 game", true], [SettingRow.Kind.FACT, "Not found", false]], "each store with its games")
	did.clear()
	_find(all, "steam").press()
	t.eq([GameLibrary.hidden(), _find(games.rows(), "steam").on, did], [["steam"], false, ["sources"]], "its switch hides it")
	_find(games.rows(), "steam").press()
	t.eq(GameLibrary.hidden(), [], "and shows it again")
	t.eq([games.needs(), _find(all, "steamgriddb").needs, _find(all, "steamgriddb").value], [0, 0, "Not set up"], "an account nobody set up is no trouble")
	Accounts.write("steamgriddb", {"key": "x"})
	Accounts.refuse("steamgriddb", true)
	var row := _find(games.rows(), "steamgriddb")
	t.eq([games.needs(), row.needs, row.mark], [1, 1, "!"], "a refused key shows at its row and at the group")
	did.clear()
	row.press()
	t.eq(did, ["steamgriddb"], "which leads to that account")
	Accounts.forget("steamgriddb")
	tools.is_looking = func() -> bool: return true
	t.eq([_find(games.rows(), "scan").value, _find(games.rows(), "scan").act.is_valid()], ["Looking now", false], "one look at a time")
	tools.is_looking = func() -> bool: return false
	# The emulated games.
	var library := RomLibrary.new()
	var menus := RomMenus.new(library, FlatpakInstall.new(), Callable(), Callable(), Callable())
	var emulated := EmulatedSettings.new(tools, library, menus)
	t.eq([emulated.needs(), emulated.rows()[0].id, _find(emulated.rows(), "server")], [0, "mine", null], "nothing to ask, no server")
	library.unclear = {"/x/one": ["a"], "/x/two": ["b"]}
	t.eq([emulated.needs(), emulated.rows()[0].id, emulated.rows()[0].needs], [2, "ask", 2], "folders nobody knows come first")
	library.free()
	# A PC has no row about the buttons of a handheld.
	var controls := ControlSettings.new(tools, ButtonMap.new())
	t.eq([_find(controls.rows(), "own"), controls.rows()[0].id, controls.rows()[-1].id], [null, "swap_confirm", "reset"], "the controls of a PC")
	_find(controls.rows(), "swap_confirm").turn(-1)
	t.eq([Prefs.read("controls/swap_confirm"), _find(controls.rows(), "swap_confirm").at], [true, 1], "a value changes at once")
	ControlsReset.run(ControlsReset.ALL)
	var sounds := SoundSettings.new(tools)
	sounds.rows()[0].press()
	t.eq([Prefs.read("sound/on"), sounds.rows()[0].on], [false, false], "sounds off")
	Prefs.remove("sound/on")


## Covers from SteamGridDB can only be chosen with a key.
func home() -> void:
	var h := HomeSettings.new(tools)
	var row := _find(h.rows(), "covers")
	t.eq([row.kind, row.value], [SettingRow.Kind.PAGE, "Uchii's own"], "without a key it leads to the account")
	Accounts.write("steamgriddb", {"key": "x"})
	t.eq(_find(h.rows(), "covers").kind, SettingRow.Kind.CHOICE, "with one it is a choice")
	Accounts.forget("steamgriddb")


func resets() -> void:
	var asked := []
	tools.menu = func(title: String, fill: Callable, pick: Callable, _bright := false, note: Variant = "") -> void: asked.append([title, fill.call(), pick, note])
	tools.close = func() -> void: did.append("closed")
	var look := LookSettings.new(tools)
	_clean()
	var row := _find(look.rows(), "reset")
	t.eq([row.act.is_valid(), row.value], [false, "Nothing to reset"], "nothing to reset")
	Prefs.write(SystemStatus.PREF, true)
	Themes.write("mode", "dark")
	Prefs.write("sound/on", false)
	Prefs.write("home/sort", "name")
	row = _find(look.rows(), "reset")
	row.press()
	t.eq([asked[0][0], asked[0][1].map(func(r: Array) -> String: return r[0])], ["Reset look?", ["keep", "do"]], "it asks, and to keep them comes first")
	asked[0][2].call("keep")
	t.eq(Prefs.read(SystemStatus.PREF), true, "keeping changes nothing")
	asked[0][2].call("do")
	t.eq([Prefs.read(SystemStatus.PREF), Themes.read("mode"), Prefs.read("sound/on")], [false, "auto", false], "only what is on the page goes back")
	SettingsReset.run(SettingsReset.ALL)
	t.eq([Prefs.read("sound/on"), Prefs.read("home/sort")], [true, "name"], "all of them: sounds go back, the home screen stays")
	Prefs.remove("home/sort")


func help() -> void:
	var news := NewVersion.new(base + "/none.json")
	var reports := Reports.new()
	var h := HelpSettings.new(tools, news, reports)
	t.eq([h.is_new(), _find(h.rows(), "new"), _find(h.rows(), "version").value], [false, null, ProjectSettings.get_setting("application/config/version")], "nothing new")
	t.eq(_find(h.rows(), "every").value, "Off", "it does not look by itself until that is chosen")
	news._kept.version = "99.0.0"
	t.eq([h.is_new(), _find(h.rows(), "new").text, _find(h.rows(), "new").is_new], [true, "Version 99.0.0 is out", true], "a newer one has a row with a dot")
	_find(h.rows(), "every").turn(1)
	t.eq(Prefs.read(NewVersion.PREF), "day", "every day")
	Prefs.remove(NewVersion.PREF)
	var said := []
	for how: String in ["looking", "ok", "offline", "trouble"]:
		news.how = how
		said.append(_find(h.rows(), "look").value)
	t.eq(said, ["Looking now", "Version 99.0.0 is out", "No internet", "GitHub has trouble"], "each result in words")
	news._kept.version = NewVersion.own()
	news.how = "ok"
	t.eq(_find(h.rows(), "look").value, "You have the newest version", "nothing newer")
	t.eq(HelpSettings.licences(base + "/nothing"), [], "no row for licences without their files")
	t.put(base + "/licences/Uchii-GPL-3.0.txt", "x")
	t.put(base + "/licences/Another.txt", "x")
	t.put(base + "/licences/Nunito-OFL.txt", "x")
	t.eq(HelpSettings.licences(base + "/licences"), ["Uchii-GPL-3.0", "Nunito-OFL", "Another"], "ours first, and one that is not known last")
	if not WindowsEmulators.is_here():
		# Only the folder of the app is there.
		var repo := ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
		var build := FileAccess.get_file_as_string(repo + "/scripts/build.sh")
		var texts := Array(DirAccess.get_files_at(repo + "/packaging")).filter(func(name_: String) -> bool: return name_.ends_with(".txt"))
		t.eq(texts.size() > 10, true, "the licences of what Uchii is made with")
		for f: String in texts:
			t.eq([build.contains("packaging/" + f), HelpSettings.LICENCES.has(f.get_basename())], [true, true], f + " is in the downloads, and has a name on the page")
	news.free()
	reports.free()


# ---- the page


class Some:
	extends SettingsGroup
	var all: Array[SettingRow] = []
	var waits := 0

	func rows() -> Array[SettingRow]:
		return all

	func needs() -> int:
		return waits


func _group(id: String, all: Array[SettingRow]) -> Some:
	var g := Some.new(tools)
	g.id = id
	g.name = id
	g.icon = "gear-six"
	g.all = all
	return g


func _made() -> Array[SettingsGroup]:
	var act := func(what: Variant, more: Variant = null) -> void: did.append(what if more == null else [more, what])
	var long: Array[SettingRow] = []
	for n in 14:
		long.append(SettingRow.action("r%d" % n, "gear-six", "Row", "", act.bind(n)))
	var one: Array[SettingRow] = [SettingRow.head("Head"), SettingRow.choice("c", "gear-six", "C", ["a", "b", "c"], 1, act.bind("choice")), SettingRow.toggle("s", "gear-six", "S", true, act.bind("switch")), SettingRow.page("p", "gear-six", "P", "", act.bind("page"))]
	return [_group("one", one), _group("empty", []), _group("long", long)]


func _open() -> SettingsPage:
	var p := SettingsPage.new(_made())
	t.root.size = Vector2i(1280, 800)
	t.root.add_child(p)
	return p


func page() -> void:
	SettingsPage.last_group = ""
	SettingsPage.last_rows.clear()
	did.clear()
	var p := _open()
	await t.process_frame
	var closed := [0]
	p.closed.connect(func() -> void: closed[0] += 1)
	t.eq([p._groups.map(func(g: SettingsGroup) -> String: return g.id), p._inside], [["one", "long"], false], "a group without rows is not there, and it begins at the groups")
	t.eq(p._list.rows.size(), 4, "its rows show at once")
	p.move(Vector2i.DOWN)
	t.eq([p.group().id, p._list.rows.size(), p._inside], ["long", 14, false], "the next group shows its rows")
	p.move(Vector2i.DOWN)
	t.eq(p.group().id, "long", "the last group is the last")
	p.move(Vector2i.UP)
	p.move(Vector2i.RIGHT)
	t.eq([p._inside, p._list.current().id], [true, "c"], "right goes into the rows, past the heading")
	# The rule for left and right.
	p.move(Vector2i.LEFT)
	p.move(Vector2i.RIGHT)
	t.eq([did, p._inside], [[["choice", 0], ["choice", 2]], true], "on a value they change it, and do not jump to the groups")
	Pad.repeats = true
	p.move(Vector2i.RIGHT)
	Pad.repeats = false
	t.eq(did.size(), 2, "holding one down does not race through the choices")
	p.move(Vector2i.DOWN)
	p.move(Vector2i.RIGHT)
	t.eq([p._list.current().id, p._inside, did.size()], ["s", true, 2], "right does nothing on a switch")
	p.move(Vector2i.LEFT)
	t.eq([p._inside, did.size()], [false, 2], "left leads from it to the groups")
	p.press("accept")
	p.press("accept")
	t.eq([did[-1], p._list.current().id], ["switch", "s"], "A goes in, to the same row, and uses it")
	p.press("page_right")
	t.eq([p.group().id, p._inside, p._list.at], ["long", true, 0], "RB goes to the next group and stays in the rows")
	p.press("page_right")
	t.eq([p.group().id, p._list.current().id], ["one", "s"], "round, and to the row from before")
	p.press("back")
	t.eq([p._inside, closed[0]], [false, 0], "B goes to the groups")
	p.press("back")
	t.eq(closed[0], 1, "and from there it closes")
	p.queue_free()
	await t.process_frame
	# Opened again.
	p = _open()
	await t.process_frame
	t.eq([p.group().id, p._inside], ["one", false], "the group is remembered")
	p.move(Vector2i.RIGHT)
	t.eq(p._list.current().id, "s", "and the row")
	p.go_to("long", "r12")
	await t.process_frame
	var there := p._list.place_of(12)
	t.eq([p._inside, p._list.current().id, p._list.scroll > 0.0], [true, "r12", true], "straight to a row that is further down")
	t.eq(there.position.y - p._list.scroll >= 0.0 and there.end.y - p._list.scroll <= p._list.size.y, true, "and it is in sight")
	p.go_to("nothing")
	t.eq(p.group().id, "long", "a group that is not there changes nothing")
	# A row that is gone.
	p.go_to("one", "p")
	(p.group() as Some).all.pop_back()
	p.update()
	t.eq(p._list.current().id, "s", "without its row the player is on the one before it")
	# What waits for the player.
	(p._groups[1] as Some).waits = 3
	p.update()
	var words := p._column.get_child(1).find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	t.eq(words, ["long", "3"], "a number at the group")
	p.queue_free()
	await t.process_frame


# ---- by touch


func _press(l: DragList, at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = at
	l._gui_input(e)


func _drag(l: DragList, from: Vector2, to: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	e.position = to
	e.relative = to - from
	l._gui_input(e)


func touch() -> void:
	SettingsPage.last_rows.clear()
	did.clear()
	var p := _open()
	await t.process_frame
	p.go_to("long")
	var l := p._list
	var at := l.place_of(2).get_center()
	_press(l, at, true)
	_press(l, at, false)
	t.eq([did, l.at], [[2], 2], "a tap uses its row")
	for i in 3:
		# A finger is never quite still.
		_press(l, at, true)
		OS.delay_msec(4)
		_drag(l, at, at + Vector2(0, 6))
		_press(l, at + Vector2(0, 6), false)
	t.eq(did, [2, 2, 2, 2], "each tap counts, also after one that moved a little")
	did.assign([2])
	_press(l, at, true)
	_drag(l, at, at - Vector2(0, 80))
	_press(l, at - Vector2(0, 80), false)
	t.eq([did, l.scroll > 60.0], [[2], true], "a drag scrolls and chooses nothing")
	t.eq([l._edges[0].visible, l._edges[1].visible], [true, true], "both ends show that it goes on")
	l._glide.speed = 0.0
	l.scroll_to(9999.0, false)
	t.eq([l.scroll, l._edges[1].visible], [l.most(), false], "not past its end")
	_press(l, at, true)
	_drag(l, at, at + Vector2(80, 0))
	_press(l, at + Vector2(80, 0), false)
	t.eq(did, [2], "a finger that slides off to the side chooses nothing")
	l._glide.speed = 0.0
	p.go_to("one", "c")
	did.clear()
	l.scroll_to(0.0, false)
	var row := l.place_of(1).get_center()
	_press(l, row, true)
	_press(l, row, false)
	t.eq(did, [["choice", 2]], "a tap on a value goes on")
	await t.process_frame
	var value := l._views[1].find_child("Value", true, false) as Control
	var arrow := Vector2(value.global_position.x - l.global_position.x - 19, row.y)
	_press(l, arrow, true)
	_press(l, arrow, false)
	t.eq(did[-1], ["choice", 0], "on the arrow to its left it goes back")
	p.queue_free()
	await t.process_frame


func paper() -> void:
	var p := PaperPage.new("Title", "\n".join(range(80).map(func(n: int) -> String: return "Line %d" % n)), {"steps": "Do this", "link": NewVersion.PAGES, "below": "Scan"})
	t.root.add_child(p)
	await t.process_frame
	t.eq(p._list.most() > 0.0, true, "a long text scrolls")
	p.move(Vector2i.DOWN)
	await t.create_timer(0.3).timeout
	t.eq(p._list.scroll, PaperPage.STEP, "with the D-pad")
	p.queue_free()
	# As long as the longest licence.
	var text := "\n".join(range(2400).map(func(n: int) -> String: return "" if n % 9 == 0 else "Line %d of a text that goes on and on" % n))
	p = PaperPage.new("Title", text)
	t.root.add_child(p)
	await t.process_frame
	t.eq(p._pieces.size() < 10, true, "a very long text is there at once, as far as it can be seen")
	for i in 200:
		await t.process_frame
	var whole := Look.label(text, 19, 700)
	whole.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	whole.size = Vector2(p._list.size.x, 0)
	t.root.add_child(whole)
	t.eq(["\n".join(p._pieces.map(func(l: Label) -> String: return l.text)) == text, p._list._tall, p._pieces.size()], [true, whole.get_minimum_size().y, 80], "then all of it, as if it was one")
	p._list.scroll_to(9999999.0, false)
	p.refresh()
	t.eq(p._list.scroll, p._list.most(), "it stays where it is when the page is made again")
	whole.free()
	p.queue_free()
	await t.process_frame
