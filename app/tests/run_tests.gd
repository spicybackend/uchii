extends SceneTree
## Run with scripts/test.sh. Every file here is made up.

var failed := 0
var checks := 0


func eq(got: Variant, want: Variant, what: String) -> void:
	checks += 1
	if typeof(got) != typeof(want) or got != want:
		failed += 1
		printerr("FAIL %s\n  got  %s\n  want %s" % [what, got, want])


func _init() -> void:
	scripts("res://src")
	scripts("res://tests")
	if failed:
		# One that cannot be read would end all this here, and never quit.
		printerr("Not every script loads, so no test ran.")
		quit(1)
		return
	vdf()
	texts()
	library()
	launcher()
	heroic()
	battery()
	await power_watch()
	navigation()
	widgets()
	play_log()
	button_map()
	every_button_map()
	search()
	accounts()
	artwork()
	achievements()
	trailers()
	places()
	grid()
	moving()
	sorting()
	holding()
	themes()
	steam_shelf()
	closing()
	closing_later()
	await load("res://tests/days_tests.gd").new(self).run()
	load("res://tests/rom_tests.gd").new(self).run()
	load("res://tests/bios_tests.gd").new(self).run()
	load("res://tests/library_tests.gd").new(self).run()
	load("res://tests/emulator_tests.gd").new(self).run()
	await load("res://tests/core_tests.gd").new(self).run()
	await load("res://tests/wii_tests.gd").new(self).run()
	load("res://tests/speed_tests.gd").new(self).run()
	await load("res://tests/display_tests.gd").new(self).run()
	await load("res://tests/pause_tests.gd").new(self).run()
	load("res://tests/border_tests.gd").new(self).run()
	load("res://tests/cover_tests.gd").new(self).run()
	await load("res://tests/lists_tests.gd").new(self).run()
	load("res://tests/epic_tests.gd").new(self).run()
	load("res://tests/xbox_tests.gd").new(self).run()
	helper()
	await late_art()
	load("res://tests/report_tests.gd").new(self).run()
	load("res://tests/button_tests.gd").new(self).run()
	await load("res://tests/input_tests.gd").new(self).run()
	load("res://tests/pointer_tests.gd").new(self).run()
	load("res://tests/mouse_tests.gd").new(self).run()
	load("res://tests/game_mode_tests.gd").new(self).run()
	await load("res://tests/shortcut_tests.gd").new(self).run()
	await load("res://tests/state_button_tests.gd").new(self).run()
	await load("res://tests/controls_tests.gd").new(self).run()
	load("res://tests/uchii_button_tests.gd").new(self).run()
	await load("res://tests/button_finder_tests.gd").new(self).run()
	await load("res://tests/panel_hold_tests.gd").new(self).run()
	await load("res://tests/hover_tests.gd").new(self).run()
	await load("res://tests/home_tests.gd").new(self).run()
	await load("res://tests/front_tests.gd").new(self).run()
	await load("res://tests/touch_tests.gd").new(self).run()
	await menus()
	await load("res://tests/activity_tests.gd").new(self).run()
	load("res://tests/message_tests.gd").new(self).run()
	await load("res://tests/achievement_tests.gd").new(self).run()
	await load("res://tests/closing_tests.gd").new(self).run()
	await load("res://tests/pcsx2_tests.gd").new(self).run()
	load("res://tests/ps2_saves_tests.gd").new(self).run()
	await load("res://tests/feedback_tests.gd").new(self).run()
	load("res://tests/safe_file_tests.gd").new(self).run()
	await load("res://tests/looks_tests.gd").new(self).run()
	await load("res://tests/settings_tests.gd").new(self).run()
	await load("res://tests/version_tests.gd").new(self).run()
	await load("res://tests/romm_tests.gd").new(self).run()
	await load("res://tests/romm_shelf_tests.gd").new(self).run()
	await load("res://tests/romm_download_tests.gd").new(self).run()
	await load("res://tests/romm_remove_tests.gd").new(self).run()
	load("res://tests/save_rule_tests.gd").new(self).run()
	await load("res://tests/saves_tests.gd").new(self).run()
	await load("res://tests/ps2_romm_tests.gd").new(self).run()
	await load("res://tests/saved_list_tests.gd").new(self).run()
	await load("res://tests/send_tests.gd").new(self).run()
	await load("res://tests/setup_finding_tests.gd").new(self).run()
	await load("res://tests/setup_tests.gd").new(self).run()
	print("%d checks, %d failed" % [checks, failed])
	quit(1 if failed else 0)


## A script nothing here uses could be broken without a test failing.
func scripts(dir: String) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			var s: GDScript = load(dir + "/" + f)
			eq(s != null and s.can_instantiate(), true, f + " loads")
	for d in DirAccess.get_directories_at(dir):
		scripts(dir + "/" + d)


## A menu shows all its rows when there is room, and scrolls when there is not.
func menus() -> void:
	root.size = Vector2i(1280, 800)
	for n: int in [4, 7, 9, 30]:
		var m := UchiiMenu.new("Settings", func() -> Array:
			return range(n).map(func(i: int) -> Array: return [str(i), "gear-six", "Row", ""]))
		root.add_child(m)
		await process_frame
		await process_frame
		var needs := m._scroll.get_child(0).get_combined_minimum_size().y as float
		eq(m._scroll.size.y >= needs, n < 30, "%d rows fit" % n)
		eq(m._scroll.size.y < m.size.y, true, "a menu of %d rows stays on the screen" % n)
		m.free()


func vdf() -> void:
	var d := Vdf.parse("\"AppState\"\n{\n // note\n \"AppID\" \"10\"\n \"name\" \"Say \\\"hi\\\" \\\\ {x}\"\n \"In\" { \"a\" \"\" }\n}")
	eq(Vdf.block(d, ["AppState"]).get("appid"), "10", "keys ignore case")
	eq(d.appstate.name, "Say \"hi\" \\ {x}", "escapes and braces inside text")
	eq(d.appstate["in"].a, "", "empty value")
	eq(Vdf.parse("\"a\" { \"b\" \"1\""), {"a": {"b": "1"}}, "a file cut short")
	eq(Vdf.parse("} } \"x\""), {}, "nonsense does not crash")
	eq(Vdf.read("/nope"), {}, "missing file")
	eq(Vdf.block({"a": "text"}, ["a", "b"]), {}, "a value where a block should be")


func texts() -> void:
	var g := Game.new()
	eq(g.playtime_text(), "Not played yet", "never played")
	for pair: Array in [[5, "5 min played"], [60, "1 h played"], [90, "1.5 h played"], [6000, "100 h played"]]:
		g.minutes = pair[0]
		eq(g.playtime_text(), pair[1], "playtime")
	eq(g.last_played_text(1000000, 0), "", "no date")
	# 29 December 2026, 01:00 in New Zealand is still the 28th in UTC.
	var now := int(Time.get_unix_time_from_datetime_string("2026-12-28T12:00:00"))
	g.last_played = now - 2 * 3600
	eq(g.last_played_text(now, 780), "Played yesterday", "days follow local midnight")
	eq(g.last_played_text(now, 0), "Played today", "same moment, UTC")
	g.last_played = now - 3 * 86400
	eq(g.last_played_text(now, 780), "Played 3 days ago", "this week")
	g.last_played = int(Time.get_unix_time_from_datetime_string("2025-03-02T12:00:00"))
	eq(g.last_played_text(now, 0), "Played 2 March 2025", "long ago")


static func wipe(dir: String) -> void:
	if WindowsEmulators.is_here():
		OS.execute("cmd", ["/c", "rmdir", "/s", "/q", dir.replace("/", "\\")])
	else:
		OS.execute("rm", ["-rf", dir])


## A file that becomes known while the tile is being made still shows.
func late_art() -> void:
	var file := "user://late_cover.png"
	Image.create_empty(60, 90, false, Image.FORMAT_RGB8).save_png(file)
	var a := Art.new()
	root.add_child(a)
	var g := Game.new()
	g.store = "xbox"
	g.id = "Made.Up_1"
	var got := []
	a.loaded.connect(func(_id: String, texture: Texture2D) -> void: got.append(texture != null))
	a.want("whole", g)
	g.cover = file
	a.forget(g)
	a.want("whole", g)
	for i in 200:
		if not got.is_empty():
			break
		await create_timer(0.02).timeout
	eq([got, a.want("whole", g) != null], [[true], true], "a cover that is known a moment later")
	a.free()
	DirAccess.remove_absolute(file)


## What the program beside Uchii says on Windows.
func helper() -> void:
	var all := WindowsHelper.read("battery 82 used 135\r\nvolume 0.55 muted\r\nbrightness 40\r\npower balanced\r\nsleep\r\n")
	eq([all.volume, all.muted, all.brightness, all.power, all.powers, all.sleeps, all.battery], [0.55, true, 0.4, "balanced", ["low-power", "balanced", "performance"], true, [82, false, false, 135]], "all Windows tells")
	eq([WindowsHelper.read("battery 64 charging -1").battery, WindowsHelper.read("battery 100 plugged -1").battery], [[64, true, true, -1], [100, false, true, -1]], "charging, and plugged in with nothing to charge")
	var none := WindowsHelper.read("")
	eq([none.volume, none.brightness, none.powers, none.sleeps, none.battery], [-1.0, -1.0, [], false, [-1, false, false, -1]], "a computer without any of it")
	eq([WindowsButtons.read("right 65552"), WindowsButtons.read("shortcut ready"), WindowsButtons.read("device 0b05:1abe"), WindowsButtons.read("")], [["right", "65552"], [], [], []], "presses among what the listener says")
	var does := func(now: String) -> Array: return ["left", "right", "shortcut"].map(func(b: String) -> String: return WindowsButtons.meaning(b, now))
	eq([does.call("front"), does.call("game"), does.call("combo"), does.call("away")], [["menu", "quick", "quick"], ["", "panel", "panel"], ["", "panel", "panel"], ["", "", ""]], "what they do on Windows")
	eq(["title Notepad", "title", "titles 5", "shortcut 12"].map(WindowsButtons.is_title), [true, true, false, false], "the title of what is in front")
	if OS.get_name() == "Linux":
		listener()
	eq(WindowsHelper.read("volume\nbattery x\nodd words here\npower").volume, -1.0, "nonsense")


## No panel really opens.
class Unopened:
	extends WindowsButtons

	func _show_or_hide() -> void:
		pass


## A stand-in for that program.
func listener() -> void:
	var says := OS.get_user_data_dir() + "/test-listener"
	put(says, "#!/bin/sh\necho 'title Café ™ 原神'\necho 'shortcut 12'\necho 'title'\necho 'left 13'\n")
	OS.execute("chmod", ["+x", says])
	WindowsHelper._path = says
	var b := Unopened.new(null)
	b.mode = "game"
	b._listen()
	eq([GameCloser.window, GameCloser.title, b._title], ["12", "Café ™ 原神", ""], "each press with the title before it, in any letters")
	b._opening = true
	b._title = "Notepad"
	b._over("14")
	eq([GameCloser.window, GameCloser.title], ["12", "Café ™ 原神"], "a press while the panel opens changes nothing about what it names")
	b.free()
	WindowsHelper._path = ""
	GameCloser.window = ""
	GameCloser.title = ""
	DirAccess.remove_absolute(says)


## A link to a folder.
func link(at: String, to: String) -> void:
	if WindowsEmulators.is_here():
		WindowsEmulators.lead(at, to)
	else:
		DirAccess.open(at.get_base_dir()).create_link(to, at)


## Gives a file this time, in Unix time.
func touch(path: String, at: int) -> void:
	path = ProjectSettings.globalize_path(path)
	if WindowsEmulators.is_here():
		OS.execute("powershell", ["-NoProfile", "-Command", "(Get-Item -LiteralPath '%s').LastWriteTimeUtc = [DateTimeOffset]::FromUnixTimeSeconds(%d).UtcDateTime" % [path.replace("'", "''"), at]])
	else:
		OS.execute("touch", ["-d", "@%d" % at, path])


## Gives a file a time long ago.
func age(path: String) -> void:
	if WindowsEmulators.is_here():
		OS.execute("powershell", ["-NoProfile", "-Command", "(Get-Item -LiteralPath '%s').LastWriteTime = '2001-01-01'" % path])
	else:
		OS.execute("touch", ["-d", "2001-01-01", path])


func put(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func app(lib: String, id: int, title: String, state := 4, last := 0) -> void:
	put("%s/steamapps/appmanifest_%d.acf" % [lib, id], "\"AppState\" { \"appid\" \"%d\" \"name\" \"%s\" \"StateFlags\" \"%d\" \"installdir\" \"d%d\" \"LastPlayed\" \"%d\" }" % [id, title, state, id, last])


func library() -> void:
	var base := OS.get_user_data_dir() + "/test-steam"
	_wipe(base)
	var root := base + "/root"
	var card := base + "/card"
	put(root + "/steamapps/libraryfolders.vdf", "\"libraryfolders\" { \"0\" { \"path\" \"%s\" } \"1\" { \"path\" \"%s\" } \"2\" { \"path\" \"/run/media/gone\" } }" % [root, card])
	app(root, 11, "Beta")
	app(root, 12, "alpha", 6)
	app(root, 13, "Half downloaded", 1026)
	app(root, 14, "Proton 99")
	put(root + "/steamapps/common/d14/toolmanifest.vdf", "x")
	app(root, 228980, "Steamworks Common Redistributables")
	app(root, 1826330, "Proton EasyAntiCheat Runtime")
	app(card, 15, "On the card", 4, 500)
	app(card, 11, "Beta again")
	put(root + "/steamapps/appmanifest_16.acf", "broken {{{")
	put(root + "/userdata/1/config/localconfig.vdf", "\"UserLocalConfigStore\" { \"Software\" { \"valve\" { \"Steam\" { \"apps\" { \"11\" { \"LastPlayed\" \"900\" \"Playtime\" \"75\" } } } } } }")
	put(root + "/appcache/librarycache/11/library_hero.jpg", "x")
	put(root + "/appcache/librarycache/11/logo.png", "x")
	put(root + "/appcache/librarycache/15/abc/library_capsule.jpg", "x")
	put(root + "/appcache/librarycache/15/def/library_hero.jpg", "x")
	put(root + "/userdata/1/config/grid/11_hero.png", "x")
	var r := SteamLibrary.scan([base + "/missing", root, root])
	var games: Array[Game] = r.games
	eq(r.found, true, "Steam is found")
	eq(games.map(func(g: Game) -> String: return g.title), ["Beta", "On the card", "alpha"], "games only, once each, last played first")
	eq(games[0].minutes, 75, "play time")
	eq(games[2].needs_update, true, "update flag")
	eq(games[0].hero.ends_with("grid/11_hero.png"), true, "the player's own art wins")
	eq(games[0].logo.ends_with("11/logo.png"), true, "art in the app's folder")
	eq(games[1].cover.ends_with("abc/library_capsule.jpg"), true, "cover in a hashed folder")
	eq(games[1].hero.ends_with("def/library_hero.jpg"), true, "hero in a hashed folder")
	eq(SteamLibrary.scan([base + "/missing"]), {"found": false, "games": [], "photos": [] as Array[Game]}, "no Steam")
	_wipe(base)


func _wipe(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir + "/" + f)
	for d in DirAccess.get_directories_at(dir):
		_wipe(dir + "/" + d)
	DirAccess.remove_absolute(dir)


func game(store: String, id: String, via := "native") -> Game:
	var g := Game.new()
	g.store = store
	g.id = id
	g.via = via
	return g


func launcher() -> void:
	var only := func(name: String) -> Callable: return func(p: String) -> bool: return p == name
	var line := func(g: Game, has: String) -> String: return " ".join(Launcher.command(g, only.call(has))).trim_prefix("env -u LD_PRELOAD -u LD_LIBRARY_PATH ")
	var steam := game("steam", "620")
	eq(line.call(steam, "steam"), "steam steam://rungameid/620", "native Steam")
	eq(line.call(steam, "flatpak"), "flatpak run com.valvesoftware.Steam steam://rungameid/620", "Flatpak Steam")
	eq(line.call(steam, "none"), "xdg-open steam://rungameid/620", "no Steam command")
	var url := "heroic://launch?appName=Quail&runner=legendary"
	eq(line.call(game("epic", "Quail", "flatpak"), "heroic"), "flatpak run com.heroicgameslauncher.hgl --no-gui --no-sandbox " + url, "Flatpak Heroic")
	eq(line.call(game("epic", "Quail"), "heroic"), "heroic --no-gui --no-sandbox " + url, "native Heroic")
	eq(line.call(game("epic", "Quail"), "none"), "xdg-open " + url, "Heroic with no command of its own")
	for bad: String in ["", "..", "a/b", "620; rm", "a&runner=x", "a b", ".hidden", "a\nb", "a\n"]:
		eq(Launcher.launch(game("epic", bad)), 0, "refused id: " + bad)
	var was := OS.get_environment("UCHII_START")
	OS.set_environment("UCHII_START", "off")
	var opened := []
	var open := func(url_: String) -> int:
		opened.append(url_)
		return OK
	eq([Launcher.launch(steam, open), opened], [-1, []], "the tests start no game")
	if OS.get_name() == "Windows":
		OS.set_environment("UCHII_START", "")
		eq([Launcher.launch(steam, open), opened], [-1, ["steam://rungameid/620"]], "without that it does")
	OS.set_environment("UCHII_START", was)


func heroic() -> void:
	var base := OS.get_user_data_dir() + "/test-heroic"
	_wipe(base)
	var root := base + "/heroic"
	var games_dir := base + "/games"
	put(games_dir + "/quail/x", "")
	put(root + "/legendaryConfig/legendary/installed.json", JSON.stringify({
		"Quail": {"title": "quail raw", "install_path": games_dir + "/quail", "is_dlc": false},
		"Lark": {"title": "Lark", "install_path": games_dir + "/quail", "is_dlc": false},
		"QuailDLC": {"title": "Hats", "install_path": games_dir + "/quail", "is_dlc": true},
		"Gone": {"title": "On a card", "install_path": base + "/missing"},
		"../evil": {"title": "Evil", "install_path": games_dir + "/quail"},
		"Odd": "not a game",
	}))
	put(root + "/store_cache/legendary_library.json", JSON.stringify({"library": [
		{"app_name": "Quail", "title": "Quail Quest", "art_square": "https://cdn1.epicgames.com/a/tall.jpg", "art_cover": "https://cdn1.epicgames.com/a/wide.jpg", "art_logo": null},
		{"app_name": "Lark", "title": "Lark", "art_square": "fallback", "art_cover": "", "overrides": {"title": "My Lark", "art_square": "file://" + games_dir + "/quail/x"}},
		{"app_name": "Owned", "title": "Not installed"}, 7]}))
	put(root + "/store/timestamp.json", JSON.stringify({"Quail": {"firstPlayed": "2026-01-01T00:00:00.000Z", "lastPlayed": "2026-12-28T12:00:00.123Z", "totalPlayed": 95}, "Lark": "odd"}))
	var r := HeroicLibrary.scan({base + "/none": "native", root: "flatpak"})
	var games: Array[Game] = r.games
	eq(r.found, true, "Heroic is found")
	eq(games.map(func(g: Game) -> String: return g.title), ["Quail Quest", "My Lark"], "installed Epic games, no add-ons, own titles kept")
	eq([games[0].minutes, games[0].last_played, games[0].via], [95, int(Time.get_unix_time_from_datetime_string("2026-12-28T12:00:00")), "flatpak"], "play time and origin")
	eq(games[0].art_urls, {"cover": "https://cdn1.epicgames.com/a/tall.jpg?w=900&h=1200&resize=1", "hero": "https://cdn1.epicgames.com/a/wide.jpg?w=1920&h=1080&resize=1"}, "art links")
	eq([games[1].cover, games[1].art_urls], [games_dir + "/quail/x", {}], "the player's own picture; a name that is not a link is left out")
	put(root + "/legendaryConfig/legendary/installed.json", "{ cut short")
	eq(HeroicLibrary.scan({root: "native"}).games.size(), 0, "a broken file")
	eq(HeroicLibrary.scan({base + "/none": "native"}).found, false, "no Heroic")
	var both: Array[Game] = [games[1], game("steam", "1"), games[0]]
	eq(GameLibrary.sorted(both)[0].title, "Quail Quest", "stores are mixed by last played")
	_wipe(base)


func battery() -> void:
	var base := OS.get_user_data_dir() + "/test-power"
	_wipe(base)
	eq(SystemStatus.power(base), [-1, false, false, -1], "no battery")
	put(base + "/AC/type", "Mains\n")
	put(base + "/AC/online", "1\n")
	put(base + "/pad/type", "Battery\n")
	put(base + "/pad/scope", "Device\n")
	put(base + "/pad/capacity", "11\n")
	eq(SystemStatus.power(base), [-1, false, false, -1], "a controller's battery is not the console's")
	if not WindowsEmulators.is_here():
		var with := func(percent: int, status: String, plug: String) -> Array:
			put(base + "/BAT0/type", "Battery\n")
			put(base + "/BAT0/capacity", "%d\n" % percent)
			put(base + "/BAT0/status", status + "\n")
			put(base + "/BAT0/energy_now", "30000000\n")
			put(base + "/BAT0/power_now", "10000000\n")
			put(base + "/AC/online", plug + "\n")
			return SystemStatus.power(base)
		eq(with.call(82, "Charging", "1"), [82, true, true, -1], "the console's battery")
		eq([with.call(100, "Full", "1"), with.call(100, "Not charging", "1"), with.call(80, "Not charging", "1")], [[100, false, true, -1], [100, false, true, -1], [80, false, true, -1]], "full, or held at a limit, it is still plugged in")
		eq(with.call(60, "Discharging", "1"), [60, false, true, -1], "the charger says so before the battery does")
		eq([with.call(60, "Discharging", "0"), with.call(100, "Full", "0")], [[60, false, false, 180], [100, false, false, -1]], "and when it is gone")
		put(base + "/usb/type", "USB\n")
		put(base + "/usb/online", "1\n")
		eq(with.call(60, "Discharging", "0")[2], false, "something else in a USB port is no charger")
		_wipe(base + "/AC")
		eq(SystemStatus.power(base)[2], true, "a USB port counts where there is nothing else")
		_wipe(base + "/usb")
		put(base + "/BAT0/status", "Full\n")
		eq(SystemStatus.power(base)[2], true, "with no word of a charger the battery is believed")
	put(base + "/light/max_brightness", "400\n7 left over\n")
	eq(SystemControl.brightest(base + "/light"), 400, "only the first line counts")
	_wipe(base)


func power_watch() -> void:
	var w := PowerWatch.new()
	var said := [[82, false, false, 90]]
	var told := [0]
	w.look = func() -> Array: return said[0]
	w.changed.connect(func() -> void: told[0] += 1)
	root.add_child(w)
	var looked := func() -> void:
		w.ask()
		for i in 200:
			if not w._looking:
				return
			await create_timer(0.01).timeout
	await looked.call()
	eq([w.now, told[0]], [[82, false, false, 90], 1], "the battery is known from the start")
	said[0] = [82, false, false, 89]
	await looked.call()
	eq([w.now[3], told[0]], [89, 1], "another guess of the time left is not news")
	said[0] = [82, false, true, -1]
	await looked.call()
	eq([w.now[2], told[0]], [true, 2], "a plug that goes in is")
	w.may = func() -> bool: return false
	said[0] = [82, false, false, 90]
	await looked.call()
	eq(w.now[2], true, "nobody looks during a game")
	eq(PowerWatch.EVERY <= 2.0, true, "it shows within two seconds")
	w.free()
	var p := StatusPill.new()
	root.add_child(p)
	var icon := func(percent: int, charging: bool, plugged: bool) -> Texture2D:
		p.show_status("10:29 pm", percent, charging, plugged)
		return p._power.get_child(0).texture
	eq(icon.call(100, false, true) != icon.call(100, false, false) and icon.call(100, false, true) != icon.call(60, true, true), true, "a full battery on the charger has a picture of its own")
	p.free()


func widget(kind: String, size: String, at: Dictionary) -> HomeWidget:
	var w := HomeWidget.make(kind, at)
	w.size = size
	return w


## The layout as text, a row per line: game letters, widget numbers, dots for slots.
func drawn(l: HomeLayout) -> String:
	var out: Array[String] = []
	for y in l.rows:
		var line := ""
		for x in l.cols:
			var s := l.at(Vector2i(x, y))
			line += "abcdefghijklmnop"[s.n] if s.kind == HomeLayout.GAME else str(s.n) if s.kind == HomeLayout.WIDGET else "."
		out.append(line)
	return "/".join(out)


func keys(n: int) -> Array[String]:
	var out: Array[String] = []
	for i in n:
		out.append("abcdefghijklmnop"[i])
	return out


func navigation() -> void:
	var none: Array[HomeWidget] = []
	eq(drawn(HomeLayout.arrange(keys(7), none, 2, 6)), "aceg../bdf...", "empty slots fill the screen")
	eq(drawn(HomeLayout.arrange(keys(7), none, 2, 3)), "aceg/bdf.", "a longer library ends with its last column")
	eq(drawn(HomeLayout.arrange(keys(0), none, 2, 2)), "../..", "no games")
	var top := widget("most_played", "L", {2: Vector2i(1, 0)})
	var clock := widget("clock", "M", {2: Vector2i(3, 0)})
	var two: Array[HomeWidget] = [top, clock]
	eq(drawn(HomeLayout.arrange(keys(5), two, 2, 6)), "a0011e/b00cd.", "games flow round widgets")
	eq(drawn(HomeLayout.arrange(keys(2), two, 1, 4)), "a01b", "one row: each widget is one tile")
	eq(drawn(HomeLayout.arrange(keys(3), two, 3, 9)), "a.000111./b.000111./c.000....", "three rows")
	clock.cells = {2: Vector2i(2, 0)}
	eq(drawn(HomeLayout.arrange(keys(2), two, 2, 6)), "a0011./b00...", "an overlap moves the later widget on")
	eq(drawn(HomeLayout.arrange(keys(2), two, 2, 6, {}, [] as Array[int], clock)), "0011../00ab..", "the held widget goes first and the other makes way")
	clock.cells = {2: Vector2i(5, 0)}
	top.cells = {2: Vector2i(4, 0)}
	eq(drawn(HomeLayout.arrange(keys(2), two, 2, 6)), "a.1100/b...00", "rather left than off the screen")
	clock.cells = {2: Vector2i(2, 0)}
	top.cells = {2: Vector2i(1, 0)}
	eq(HomeLayout.arrange(keys(2), two, 2, 6, {}, [] as Array[int], clock).find(HomeLayout.WIDGET, 1).rect, Rect2i(2, 0, 2, 1), "the held widget is where it was put")
	clock.cells = {2: Vector2i(9, 7)}
	eq(HomeLayout.arrange(keys(0), two, 2, 4).find(HomeLayout.WIDGET, 1).rect, Rect2i(9, 1, 2, 1), "a row that does not exist")
	clock.cells = {2: Vector2i(3, 0)}
	var l := HomeLayout.arrange(keys(5), two, 2, 6)
	eq(l.step(Vector2i(0, 1), Vector2i.RIGHT), Vector2i(1, 1), "right, onto a large widget, on the lower row")
	eq(l.step(Vector2i(1, 1), Vector2i.RIGHT), Vector2i(3, 1), "and past it, still on that row")
	eq(l.step(Vector2i(3, 1), Vector2i.LEFT), Vector2i(2, 1), "and back")
	eq(l.step(Vector2i(2, 1), Vector2i.UP), Vector2i(2, 1), "up inside a widget that fills the column stays")
	eq(l.step(Vector2i(0, 0), Vector2i.LEFT), Vector2i(0, 0), "left at the start stays")
	eq(l.step(Vector2i(5, 1), Vector2i.RIGHT), Vector2i(5, 1), "right at the end stays")
	eq(l.at(l.step(Vector2i(5, 0), Vector2i.DOWN)).kind, HomeLayout.SLOT, "down onto an empty slot")


func widgets() -> void:
	var w := widget("clock", "S", {2: Vector2i(5, 1)})
	w.tint = "sky"
	var c := ConfigFile.new()
	c.set_value("home", "widgets", [w.write()])
	var d := ConfigFile.new()
	d.parse(c.encode_to_text())
	eq(HomeWidget.read(d.get_value("home", "widgets")[0]).write(), w.write(), "a widget survives the settings file")
	eq(HomeWidget.read({"kind": "bomb"}), null, "an unknown widget")
	eq(HomeWidget.read("clock"), null, "not a widget")
	var odd := HomeWidget.read({"kind": "most_played", "size": "S", "tint": "x", "cells": {"2": 3}})
	eq([odd.size, odd.tint, odd.cells], ["L", "plain", {}], "odd values fall back")
	odd.next_size()
	eq(odd.size, "M", "sizes go round, only those it has")
	w.cells = {2: Vector2i(4, 1)}
	eq(w.wanted(1), Vector2i(2, 1), "the same place with larger tiles")


## A total that could not be read for once must not count as played again.
func bad_looks(file: String, noon: int) -> void:
	var a := game("steam", "1")
	var b := game("rom", "2")
	var all: Array[Game] = [a, b]
	var look := func(steam: int, rom: int, user := "/steam/userdata/11", later := 0) -> Array[int]:
		a.minutes = steam
		a.steam_user = user
		b.minutes = rom
		var log := PlayLog.new(file)
		log.note(all, noon + later, 0)
		return log.last_days(3, noon, 0)
	a.last_played = noon - 86400
	b.last_played = noon - 86400
	eq(look.call(6000, 0), [0, 0, 0] as Array[int], "the first look at a game adds nothing")
	eq(look.call(6000, 300), [0, 300, 0] as Array[int], "a ROM counts from nothing")
	eq([look.call(6000, 0), look.call(6000, 300)], [[0, 300, 0] as Array[int], [0, 300, 0] as Array[int]], "play times that were held once do not count twice")
	eq([look.call(0, 300), look.call(6000, 300)], [[0, 300, 0] as Array[int], [0, 300, 0] as Array[int]], "nor does half a file of Steam")
	eq([look.call(10, 300, "/steam/userdata/22"), look.call(6000, 300)], [[0, 300, 0] as Array[int], [0, 300, 0] as Array[int]], "nor going to another account and back")
	a.last_played = noon
	eq([look.call(6030, 300), look.call(25, 300, "/steam/userdata/22")], [[0, 300, 30] as Array[int], [0, 300, 45] as Array[int]], "each goes on from its own total")

	# The very first look was the bad one.
	DirAccess.remove_absolute(file)
	a.last_played = 0
	look.call(0, 0)
	a.last_played = noon - 86400
	eq(look.call(6000, 0), [0, 0, 0] as Array[int], "what was played before that is not new")
	DirAccess.remove_absolute(file)
	a.last_played = 0
	look.call(0, 0)
	a.last_played = noon + 1800
	eq(look.call(6030, 0, "/steam/userdata/11", 1860), [0, 0, 31] as Array[int], "nor is more counted than there was time for")
	DirAccess.remove_absolute(file)
	a.last_played = 0
	look.call(0, 0)
	a.last_played = noon + 1800
	eq(look.call(30, 0, "/steam/userdata/11", 1860), [0, 0, 30] as Array[int], "a new game counts from its first minute")

	# From an older version, which knew no accounts.
	var day := PlayLog.date(PlayLog.day_number(noon, 0) - 1)
	FileAccess.open(file, FileAccess.WRITE).store_string(JSON.stringify({"seen": {"steam:1": 5000, "rom:2": 300}, "days": {day: {"steam:1": 77}}, "since": day}))
	a.last_played = noon
	eq(look.call(6000, 300), [0, 77, 0] as Array[int], "after the update the first look adds nothing, and the days stay")
	eq(look.call(6010, 300), [0, 77, 10] as Array[int], "and then it counts on")
	eq(PlayLog.new(file)._seen.keys(), ["rom:2", "steam:1@11"], "the old total is not kept beside it")
	if OS.get_name() == "Linux":
		FileAccess.set_unix_permissions(file, 0)
		var log := PlayLog.new(file)
		log.note(all, noon, 0)
		eq(log.last_days(3, noon, 0), [0, 0, 0] as Array[int], "while its own file is held nothing is counted")
		FileAccess.set_unix_permissions(file, FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER)
		log.note(all, noon, 0)
		eq(log.last_days(3, noon, 0), [0, 77, 10] as Array[int], "and then it goes on from there")
	DirAccess.remove_absolute(file)


func play_log() -> void:
	var file := OS.get_user_data_dir() + "/test-play-log.json"
	DirAccess.remove_absolute(file)
	var noon := int(Time.get_unix_time_from_datetime_string("2026-12-29T12:00:00"))
	var a := game("steam", "1")
	a.title = "A"
	a.minutes = 600
	a.last_played = noon - 86400
	var b := game("epic", "B")
	b.title = "B"
	var both: Array[Game] = [a, b]
	var log := PlayLog.new(file)
	log.note(both, noon, 0)
	eq(log.last_days(7, noon, 0), [0, 0, 0, 0, 0, 0, 0] as Array[int], "old play time is not counted as today")
	a.minutes = 690
	b.minutes = 20
	b.last_played = noon
	log = PlayLog.new(file)
	log.note(both, noon + 1200, 0)
	log.note(both, noon + 1200, 0)
	eq(log.last_days(3, noon, 0), [0, 90, 20] as Array[int], "each on the day it was played, once, across restarts")
	eq(log.last_days(1, noon, 13 * 3600), [0] as Array[int], "days are local: it is already tomorrow in Auckland")
	var f := WidgetFacts.from(both, log, noon, 0)
	eq([f.top[0].title, f.total_minutes, f.top.size(), f.week_minutes], ["A", 710, 2, 110], "facts")
	eq("".join(f.week_letters), "WTFSSMT", "29 December 2026 is a Tuesday")
	FileAccess.open(file, FileAccess.WRITE).store_string("{ cut")
	eq(PlayLog.new(file).last_days(1, noon, 0), [0] as Array[int], "a broken log starts again")
	DirAccess.remove_absolute(file)
	bad_looks(file, noon)
	eq([WidgetFacts.hours(0), WidgetFacts.hours(45), WidgetFacts.hours(90), WidgetFacts.hours(120), WidgetFacts.hours(6900)], ["0 h", "45 min", "1.5 h", "2 h", "115 h"], "hours")


func button_map() -> void:
	var was := FileAccess.get_file_as_string("res://tests/legion_go_map.yaml")
	eq(ButtonMap.name_of(was), "OpenGamepadUI Default", "the name of a map")
	eq(ButtonMap.remapped(was, "away", "right"), was, "nothing asked, nothing changed")
	var ours := ButtonMap.remapped(was, "front", "right")
	eq([ButtonMap.name_of(ours), ButtonMap.is_ours(ours), ButtonMap.is_ours(was)], ["Uchii menus right", true, false], "ours is marked, and says for which button")
	eq(sent(ours, "Guide"), "KeyF14", "the left button opens our menu")
	eq(sent(ours, "QuickAccess"), "KeyF13", "the right one our quick settings")
	eq(sent(ours, "RightTop"), "Guide East", "the others are kept")
	eq(ours.count("- name:"), was.count("- name:") + 2, "nothing is lost")
	var both := ButtonMap.remapped(was, "front", "menu")
	eq([sent(both, "Select"), sent(both, "Start"), sent(both, "Guide"), sent(both, "QuickAccess")], ["KeyF14", "KeyF13", "Select", "Start"], "swapped, with our menus")
	var game := ButtonMap.remapped(was, "away", "menu")
	eq([sent(game, "Select"), sent(game, "Start"), sent(game, "Guide"), sent(game, "QuickAccess")], ["Guide", "QuickAccess", "Select", "Start"], "swapped, in a game")
	var again := ButtonMap.remapped(both, "front", "menu")
	eq(again.count("button: Start\n  target"), 1, "a button is mapped once")
	eq(ButtonMap.remapped("garbage", "front", "menu"), "garbage", "a map that makes no sense is left alone")
	var play := ButtonMap.remapped(was, "game", "right")
	eq([sent(play, "Guide"), sent(play, "QuickAccess"), sent(play, "Start")], ["Guide", "ui_r3", "itself"], "in a game")
	play = ButtonMap.remapped(was, "game", "menu")
	eq([sent(play, "Guide"), sent(play, "QuickAccess"), sent(play, "Select"), sent(play, "Start")], ["Select", "Start", "Guide", "ui_r3"], "in a game, swapped")
	var combo := ButtonMap.remapped(was, "combo", "right")
	eq([sent(combo, "Guide"), sent(combo, "QuickAccess"), ButtonMap.name_of(combo)], ["Guide", "ui_r3 KeyPause", "Uchii combo right"], "with a key that emulators see")
	eq(Array(combo.split("\n- name:")).any(func(m: String) -> bool: return m.contains("ui_r3") and m.contains("KeyPause")), false, "each in a mapping of its own, or the key comes later")
	var panel := ButtonMap.remapped(was, "panel", "menu")
	eq([sent(panel, "South"), sent(panel, "DPadUp"), sent(panel, "QuickAccess"), sent(panel, "Start"), sent(panel, "West")], ["KeyF15", "KeyUp", "KeyF24", "KeyF13", "KeyF24"], "with the panel open")
	eq(panel.count("axis:") - was.count("axis:"), 8, "the sticks too")
	eq(ButtonMap.meaning("/x/dbus0: org.shadowblip.Input.DBusDevice.InputEvent ('ui_r3', 1.0)"), "panel", "the signal")
	eq(ButtonMap.meaning("/x/dbus0: org.shadowblip.Input.DBusDevice.InputEvent ('ui_r3', 0.0)"), "let go", "and its end")
	eq(ButtonMap.meaning("/x: org.freedesktop.DBus.Properties.PropertiesChanged ('y', {'ProfileName': <'OpenGamepadUI Default'>}, [])"), "map", "another map")
	eq(ButtonMap.meaning("/x: org.freedesktop.DBus.Properties.PropertiesChanged ('y', {'ProfileName': <'Uchii game'>}, [])"), "", "our own map")
	var odd := "a \"b\" $HOME `x` \\ c"
	var out := []
	if OS.get_name() == "Linux":
		OS.execute("printf", ["%s", ButtonMap.for_shell(odd)], out)
		eq(out[0], odd, "arguments arrive as they were")


## Each choice as InputPlumber gets it, against the table in UchiiButton.
func every_button_map() -> void:
	var was := FileAccess.get_file_as_string("res://tests/legion_go_map.yaml")
	var said := func(map: String, button: String) -> String:
		var it: String = {"Select": "Select", "Start": "Start"}.get(button, "itself") if sent(map, button) == "itself" else sent(map, button)
		return {"ui_r3": "quick", "ui_r3 KeyPause": "quick+", "KeyF13": "quick", "KeyF14": "menu", "Guide": "steam", "QuickAccess": "steam_quick", "Select": "view", "Start": "start"}.get(it, it)
	for choice: String in UchiiButton.FOUR + ["LeftPaddle1", "RightPaddle3", UchiiButton.SIDE]:
		var does := UchiiButton.does(choice, true)
		for id: String in does:
			var button := UchiiButton.capability(id, choice)
			var about := "%s with %s, " % [button, choice]
			var front: String = said.call(ButtonMap.remapped(was, "front", choice), button)
			eq({"view": "quick", "start": "menu"}.get(front, front), does[id][0], about + "in Uchii")
			eq(said.call(ButtonMap.remapped(was, "game", choice), button), does[id][1], about + "in games")
			eq(said.call(ButtonMap.remapped(was, "combo", choice), button), "quick+" if does[id][1] == "quick" else does[id][1], about + "with a key for the emulators")
			var away: String = UchiiButton.does(choice, false)[id][1]
			var there: String = said.call(ButtonMap.remapped(was, "away", choice), button)
			eq(there, away if UchiiButton.is_traded(choice) or id in ["view", "menu"] else "itself", about + "in other games")
		var key := ButtonMap.button_of(choice)
		eq(sent(ButtonMap.remapped(was, "panel", choice), key), "KeyF13", choice + " closes the panel again")
		eq(ButtonMap.sits_of(ButtonMap.remapped(was, "game", choice)), choice, choice + " can be read from the map")
		eq(ButtonMap.remapped(ButtonMap.remapped(was, "game", choice), "game", choice).count("button: %s\n  target" % key), 1, choice + " is mapped once")
	for choice: String in [UchiiButton.OFF, PanelHold.BOTH]:
		for mode: String in ["front", "game", "combo", "away"]:
			eq(ButtonMap.remapped(was, mode, choice), was, "%s: the player's own map stays, %s" % [choice, mode])
		eq(sent(ButtonMap.remapped(was, "panel", choice), "South"), "KeyF15", "but the panel has the controller")
	eq([ButtonMap.sits_of(was), ButtonMap.sits_of("name: Uchii menus swapped\n"), ButtonMap.sits_of("name: Uchii combo\n")], ["off", "menu", "right"], "maps of an older version too")
	# While the player looks for one, each says which it is, whatever it does.
	UchiiButton.backs = ["LeftPaddle1", "RightPaddle1", UchiiButton.SIDE]
	for choice: String in ["right", "menu", "LeftPaddle1", UchiiButton.OFF]:
		var find := ButtonMap.remapped(was, "find", choice)
		eq(["Guide", "QuickAccess", "Select", "Start", "LeftPaddle1", "RightPaddle1", UchiiButton.SIDE, "South"].map(func(x: String) -> String: return sent(find, x)), ["KeyF14", "KeyF13", "Select", "Start", "KeyF17", "KeyF18", "KeyF19", "itself"], "each has a sign of its own, with " + choice)
		eq(ButtonMap.sits_of(find), "find", "and the map says what it is for")
	UchiiButton.backs = []
	eq(ButtonMap.FIND_BACKS.size() > UchiiButton.BACKS.size(), true, "there is a key for every back button")
	# In a game the one that is Steam's must not look like the one to hold.
	var learn := ButtonMap.remapped(was, "learn", "LeftPaddle1")
	eq([sent(learn, "LeftPaddle1"), sent(learn, "QuickAccess"), sent(learn, "Guide")], ["KeyF13", "KeyF14", "KeyF14"], "only the one that is held counts for shortcuts")


## What a map sends for a button.
func sent(profile: String, button: String) -> String:
	var out: Array[String] = []
	for block in profile.split("\n- name:"):
		if block.contains("button: %s\n  target_events:" % button):
			for line in block.get_slice("target_events:", 1).split("\n"):
				if line.contains("button: ") or line.contains("keyboard: ") or line.contains("dbus: "):
					out.append(line.get_slice(": ", 1))
	return "itself" if out.is_empty() else " ".join(out)


func search() -> void:
	var games: Array[Game] = []
	for title: String in ["Sea of Stars", "FINAL FANTASY XIII", "FINAL FANTASY VII", "FINAL FANTASY X/X-2 HD Remaster", "Tomb Raider: Game of the Year Edition", "Pokémon Stars", "NieR:Automata™", "Hades", "Death's Door", "The Jackbox Party Pack 3"]:
		var g := game("steam", str(games.size()))
		g.title = title
		games.append(g)
	var first := func(text: String) -> Variant:
		var r := GameSearch.find(games, text)
		return r[0].title if not r.is_empty() else null
	eq(GameSearch.find(games, " ").size(), 10, "no text, all games")
	eq(first.call("ff7"), "FINAL FANTASY VII", "ff7")
	eq(first.call("ffvii"), "FINAL FANTASY VII", "ffvii")
	eq(first.call("ff13"), "FINAL FANTASY XIII", "ff13")
	eq(first.call("final fantasy 7"), "FINAL FANTASY VII", "the number written out")
	eq(first.call("raid"), "Tomb Raider: Game of the Year Edition", "a word in the middle")
	eq(first.call("pokemon"), "Pokémon Stars", "without accents")
	eq(first.call("nierauto"), "NieR:Automata™", "without punctuation")
	eq(first.call("deaths"), "Death's Door", "without the apostrophe")
	eq(first.call("jackbox party pack 3"), "The Jackbox Party Pack 3", "without The")
	eq(GameSearch.find(games, "stars").map(func(g: Game) -> String: return g.title), ["Sea of Stars", "Pokémon Stars"], "equal matches keep their order")
	eq(first.call("adesh"), null, "not across nothing")
	eq(first.call("zzz"), null, "no match")


func accounts() -> void:
	eq(QrCode.make("x".repeat(107)), [], "too long for a code")
	for text: String in ["hi", "http://192.168.1.20:8737/0123456789abcdef", "x".repeat(106)]:
		var code := QrCode.make(text)
		var image := Image.create_empty(code.size() + 8, code.size() + 8, false, Image.FORMAT_L8)
		image.fill(Color.WHITE)
		for y in code.size():
			for x in code.size():
				if code[y][x]:
					image.set_pixel(x + 4, y + 4, Color.BLACK)
		image.resize(image.get_width() * 6, image.get_height() * 6, Image.INTERPOLATE_NEAREST)
		var file := ProjectSettings.globalize_path("user://qr_test.png")
		image.save_png(file)
		var out := []
		if OS.execute("zbarimg", ["-q", "--raw", file], out) == 0:
			eq(out[0].strip_edges(), text, "a scanner reads the code")
		else:
			print("no zbarimg, or it could not read the code for %d letters" % text.length())
		DirAccess.remove_absolute(file)
	var net := [
		{"name": "virbr0", "friendly": "virbr0", "addresses": ["192.168.122.1"]},
		{"name": "enp1s0", "friendly": "enp1s0", "addresses": ["10.0.0.5"]},
		{"name": "tailscale0", "friendly": "tailscale0", "addresses": ["100.64.0.1"]},
		{"name": "wlp1s0", "friendly": "wlp1s0", "addresses": ["fe80::1", "192.168.1.20"]},
	]
	eq(PhoneLink._address(net), "192.168.1.20", "the Wi-Fi address")
	eq(PhoneLink._address(net.slice(0, 3)), "10.0.0.5", "a cable otherwise")
	eq(PhoneLink._address(net.slice(0, 1)), "", "never a virtual one")
	var link := PhoneLink.new()
	link._path = "/secret"
	var got := []
	link.got.connect(func(service: String, values: Dictionary) -> void: got.append([service, values]))
	eq(link.answer("GET /secret HTTP/1.1\r\nHost"), "", "waits for the rest")
	eq(link.answer("GET / HTTP/1.1\r\n\r\n").get_slice("\r\n", 0), "HTTP/1.1 404 Not Found", "no page without the secret")
	eq(link.answer("POST /other HTTP/1.1\r\nContent-Length: 0\r\n\r\n").get_slice("\r\n", 0), "HTTP/1.1 404 Not Found", "no sending either")
	eq(link.answer("GET /secret HTTP/1.1\r\n\r\n").contains("name='service' value='retro'"), true, "the form")
	eq(link.answer("GET /secret HTTP/1.1\r\n\r\n").contains("href='/secret/icon.png'"), true, "the page has our icon")
	eq(link.answer("GET / HTTP/1.1\r\n\r\n").contains("secret"), false, "a wrong address does not learn the right one")
	eq(link.icon_for("GET /icon.png HTTP/1.1\r\n\r\n").size() + link.icon_for("GET /secret HTTP/1.1\r\n\r\n").size(), 0, "no icon without the secret")
	var sent := link.icon_for("GET /secret/icon.png HTTP/1.1\r\n\r\n")
	var picture := Image.new()
	eq([picture.load_png_from_buffer(sent.slice(sent.get_string_from_ascii().find("\r\n\r\n") + 4)), picture.get_size()], [OK, Vector2i(128, 128)], "the icon arrives whole")
	var body := "service=retro&user=J%C3%B6+x&key=a%26b"
	var head := "POST /secret HTTP/1.1\r\ncontent-length: %d\r\n\r\n" % body.length()
	eq(link.answer(head + body.left(9)), "", "waits for the whole form")
	eq(link.answer(head + body).get_slice("\r\n", 0), "HTTP/1.1 200 OK", "the form is taken")
	eq(got, [["retro", {"user": "Jö x", "key": "a&b"}]], "what was typed")
	eq(link.answer("POST /secret HTTP/1.1\r\nContent-Length: 9\r\n\r\nservice=x").get_slice("\r\n", 0), "HTTP/1.1 400 Bad Request", "an unknown service")
	link.free()


func artwork() -> void:
	var good := {"url": "https://cdn2.steamgriddb.com/grid/a.png", "thumb": "https://cdn2.steamgriddb.com/thumb/a.jpg", "author": {"name": "Ann"}}
	var bad := good.duplicate()
	bad.url = "https://evil.example/steamgriddb.com/a.png"
	eq(SteamGrid.read({"data": [good, bad, 3, {}]}), [{"url": good.url, "thumb": good.thumb, "by": "Ann"}], "only SteamGridDB's own pictures")
	eq(SteamGrid.read("nonsense"), [], "an answer that makes no sense")
	for url: String in ["https://evilsteamgriddb.com/a", "http://cdn2.steamgriddb.com/a", "https://steamgriddb.com.evil.example/a"]:
		eq(SteamGrid.is_theirs(url), false, url)
	var g := game("steam", "987654321")
	var dir := SteamGrid.folder(g)
	put(dir + "/auto.png", "x")
	put(dir + "/hero.jpg", "x")
	SteamGrid.dress(g, true)
	eq([g.square, g.hero], [dir + "/auto.png", dir + "/hero.jpg"], "fetched cover and chosen banner")
	SteamGrid.dress(g, false)
	eq(g.square, "", "fetched covers can be off")
	put(dir + "/square.webp", "x")
	SteamGrid.dress(g, false)
	eq(g.square, dir + "/square.webp", "a chosen cover always counts")
	SteamGrid.reset(g, "square")
	SteamGrid.dress(g, true)
	eq(g.square, "", "back to Uchii's own, also with fetched covers on")
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir + "/" + f)
	put(dir + "/auto.none", "")
	SteamGrid.dress(g, true)
	eq(g.square, "", "a note that there is none is no picture")
	DirAccess.remove_absolute(dir + "/auto.none")
	DirAccess.remove_absolute(dir)
	# A system has pictures of its own, from the page of the machine itself.
	eq(RomSystems.ART.keys(), RomSystems.ALL.keys().filter(func(id: String) -> bool: return RomSystems.ART.has(id)), "only systems there are")
	eq(RomSystems.ART.size(), RomSystems.ALL.size(), "every system has a page with art")
	var ps2 := game("system", "ps2")
	ps2.system = "ps2"
	var where := []
	var sgdb := SteamGrid.new()
	sgdb._where(ps2, func(at: String) -> void: where.append(at))
	sgdb.free()
	eq(where, ["game/5327252"], "a system is not searched for by name")
	eq(SteamGrid.folder(ps2), "user://art/custom/system/ps2", "apart from any game's pictures")


func achievements() -> void:
	var user := "user://test_steam_user"
	var cache := user + "/config/librarycache"
	put(cache + "/achievement_progress.json", '{"mapCache":[[10,{"unlocked":3,"total":12}],[20,{"unlocked":0,"total":0}],"x"]}')
	put(cache + "/10.json", '[[1,{}],["achievements",{"data":{"nAchieved":2,"nTotal":3,"vecHighlight":[{"strID":"a","strName":"A","bAchieved":true,"rtUnlocked":5,"flAchieved":9.5},{"strID":"b","strName":"B","bAchieved":false,"flAchieved":50}],"vecAchievedHidden":[{"strID":"c","strName":"C","bAchieved":true,"rtUnlocked":7}],"vecUnachieved":[{"strID":"b","strName":"B","bAchieved":false}]}}]]')
	eq(SteamAchievements.counts(user), {"10": Vector2i(3, 12)}, "counts, without games that have none")
	var a := SteamAchievements.of(user, "10")
	eq([a.done, a.total, a.list.map(func(x: Dictionary) -> String: return x.name)], [2, 3, ["C", "A", "B"]], "newest first, each once")
	eq(SteamAchievements.of(user, "11").total, 0, "a game Steam noted nothing about")
	for f: String in ["achievement_progress.json", "10.json"]:
		DirAccess.remove_absolute(cache + "/" + f)
	var r := Retro.read({"User": "xelnia", "TotalPoints": 8317, "Rank": 4616, "RecentlyPlayed": [{"GameID": 15758, "Title": "Crazy Kong", "ConsoleName": "Arcade", "ImageIcon": "/Images/068578.png", "AchievementsTotal": 43}, 5],
		"Awarded": {"15758": {"NumPossibleAchievements": 43, "NumAchieved": 41}}, "RecentAchievements": {"15758": {"1": {"Title": "Old", "DateAwarded": "2023-03-08 08:00:00"}, "2": {"Title": "New", "DateAwarded": "2023-03-09 08:00:00", "BadgeName": "325551"}}}})
	eq([r.user, r.points, r.games.size(), r.games[0].done, r.games[0].total, r.recent.title], ["xelnia", 8317, 1, 41, 43, "New"], "a RetroAchievements answer")
	eq(Retro.read({"User": "x", "RecentlyPlayed": [], "Awarded": [], "RecentAchievements": []}).games, [], "a new account")
	eq([PocketWidget._grouped(5), PocketWidget._grouped(8317), PocketWidget._grouped(1234567)], ["5", "8,317", "1,234,567"], "thousands")


func trailers() -> void:
	var movie := func(url: String, main: bool) -> Dictionary: return {"hls_h264": url, "highlight": main}
	var at := "https://video.akamai.steamstatic.com/a/hls_264_master.m3u8?t=1"
	var page := func(movies: Array) -> Dictionary: return {"10": {"data": {"movies": movies}}}
	eq(Trailers.playlist(page.call([movie.call(at + "2", false), movie.call(at, true)]), "10"), at, "the main trailer")
	eq(Trailers.playlist(page.call([movie.call("https://evil.example/x.m3u8", true)]), "10"), "", "only from Steam")
	eq(Trailers.playlist({"10": {"success": false}}, "10"), "", "a game without a page")
	eq(Trailers.variant("#EXTM3U\n#EXT-X-STREAM-INF:RESOLUTION=1920x1080\nbig.m3u8\n#EXT-X-STREAM-INF:RESOLUTION=854x480\nsmall.m3u8\n"), "small.m3u8", "the small one")
	eq(Trailers.pieces("#EXTM3U\n#EXT-X-MAP:URI=\"init.m4s\"\n#EXTINF:3\n1.m4s\n#EXTINF:3\n2.m4s\n"), ["init.m4s", "1.m4s", "2.m4s"] as Array[String], "the pieces in order")
	eq(Prefs.DEFAULTS["art/trailers"], false, "off until the player wants them")
	eq(Trailers.pieces("#EXT-X-MAP:URI=\"../../x\"\n1.m4s\n"), [] as Array[String], "nothing outside its folder")


func themes() -> void:
	for dark: bool in [false, true]:
		var c: Dictionary = Look.DARK if dark else Look.LIGHT
		for name_: String in Themes.ACCENTS:
			Themes.trying = name_
			Themes.apply(dark)
			eq(Look.c.accent, Themes.ACCENTS[name_][1 if dark else 0], name_ + " as it was picked")
			eq(Themes.contrast(Look.c.line, c.bg) >= 2.2 and Themes.contrast(Look.on_accent, Look.c.accent) >= 3.0, true, name_ + " can be seen and read, dark %s" % dark)
		for odd: Color in [Color.WHITE, Color.BLACK, Color("#F6EFE9"), Color("#1D1A20"), Color("#FFFF00"), Color("#0000FF")]:
			Themes.trying = odd
			Themes.apply(dark)
			eq(Themes.contrast(Look.c.accent, c.bg) >= 2.2 and Themes.contrast(Look.on_accent, Look.c.accent) >= 3.0, true, "a custom %s can be seen, dark %s" % [odd.to_html(false), dark])
	eq(Themes.ACCENTS.keys().slice(0, 3), ["pool blue", "lamp amber", "garden lime"], "the colours of Uchii come first")
	var kept: String = Prefs.read("theme_pocket/accent")
	for old: String in Themes.REPLACED:
		Prefs.write("theme_pocket/accent", old)
		eq([Themes.ACCENTS.has(old), Themes.read("accent")], [false, Themes.REPLACED[old]], old + " became one of ours")
	Prefs.write("theme_pocket/accent", Themes.ACCENTS.keys()[0])
	var picker := AccentLayer.new()
	picker.move(Vector2i.LEFT)
	eq(picker._names[picker._at], Themes.CUSTOM, "left of the first colour is the last")
	picker.move(Vector2i.RIGHT)
	eq(picker._at, 0, "and right of the last is the first")
	picker.free()
	Prefs.write("theme_pocket/accent", kept)
	eq(Look.LIGHT.accent, Themes.ACCENTS[Prefs.DEFAULTS["theme_pocket/accent"]][0], "the theme itself is not changed")
	Themes.trying = null
	Themes.apply(false)


func closing() -> void:
	var props := "GAMESCOPE_FOCUSED_WINDOW(CARDINAL) = 77\nGAMESCOPE_FOCUSABLE_WINDOWS(CARDINAL) = 55, 769, 20, 77, 1234, 42\nGAMESCOPE_FOCUS_DISPLAY(CARDINAL) = 12602, 0, 75\n"
	eq(GameCloser.in_front(props), {"window": 77, "app": 1234, "pid": 42, "display": ":1"}, "the window in front")
	eq([GameCloser.in_front(""), GameCloser.in_front("GAMESCOPE_FOCUSED_WINDOW(CARDINAL) = 9\n")], [{}, {}], "none in front")
	# Steam (20) runs Uchii (31) and a game (42); Heroic is ours (50) or was open already (70).
	var steam := "reaper SteamLaunch AppId=%d -- x"
	var all := {1: [0, "init"], 20: [1, "steam"], 30: [20, steam % 99], 31: [30, "uchii"], 40: [20, steam % 1234], 41: [40, "proton"], 42: [41, "game.exe"], 43: [40, "wineserver"],
		50: [31, "heroic"], 51: [50, "legendary"], 52: [51, "epic.exe"], 53: [1, "wineserver"], 60: [31, "flatpak run emulator"], 61: [60, "emulator"], 70: [1, "heroic"], 71: [70, "other.exe"], 80: [1, "something"], 81: [80, "child"]}
	for p: int in all:
		all[p] = {"parent": all[p][0], "command": all[p][1]}
	var heroic := func(p: int) -> String: return {51: "Fern", 52: "Fern", 53: "Fern", 71: "Moss"}.get(p, "")
	var of := func(p: int) -> Array:
		var out := GameCloser.belonging(p, all, 31, heroic)
		out.sort()
		return out
	eq(of.call(42), [41, 42, 43], "a Steam game, and not Steam")
	eq(of.call(52), [51, 52, 53], "an Epic game, and not Heroic")
	eq(of.call(71), [71], "one from a Heroic that was open")
	eq(of.call(61), [60, 61], "an emulator we started")
	eq(of.call(80), [80, 81], "anything else")
	eq([GameCloser.is_over("5 (a) Z b) S 1 5"), GameCloser.is_over("5 (game) Z 1 5"), GameCloser.is_over("")], [false, true, true], "ended, but still listed")
	eq([of.call(31), of.call(30), of.call(20), of.call(999)], [[], [], [], []], "never us, nor Steam")


## Close game on Linux, in Game Mode and on a desktop, with a stand-in that says
## which window is in front. Two programs of ours stand for games.
func closing_later() -> void:
	if OS.get_name() != "Linux":
		return
	var dir := OS.get_user_data_dir() + "/test-front"
	put(dir + "/xprop", "#!/bin/sh\ncase \"$*\" in\n*-display*) printf 'GAMESCOPE_FOCUSED_WINDOW(CARDINAL) = 7\\nGAMESCOPE_FOCUSABLE_WINDOWS(CARDINAL) = 7, 1234, %s\\n' \"$(cat '" + dir + "/pid')\";;\n*-id*) echo \"_NET_WM_PID(CARDINAL) = $(cat '" + dir + "/pid')\";;\n*) echo '_NET_ACTIVE_WINDOW(WINDOW): window id # 0x7';;\nesac\n")
	OS.execute("chmod", ["+x", dir + "/xprop"])
	var was := {}
	for key: String in ["PATH", "GAMESCOPE_WAYLAND_DISPLAY", "SteamGamepadUI", "DISPLAY"]:
		was[key] = OS.get_environment(key)
	OS.set_environment("PATH", dir + ":" + was.PATH)
	OS.set_environment("DISPLAY", "")
	for mode: String in ["1", ""]:
		OS.set_environment("GAMESCOPE_WAYLAND_DISPLAY", "made-up" if mode != "" else "")
		OS.set_environment("SteamGamepadUI", mode)
		var named := OS.create_process("sleep", ["60"])
		var other := OS.create_process("sleep", ["60"])
		put(dir + "/pid", str(named))
		GameCloser.note_front()
		var where := "in Game Mode" if mode != "" else "on a desktop"
		eq(GameCloser._front.get("pid"), named, "what is in front is known when the panel opens, " + where)
		put(dir + "/pid", str(other))
		GameCloser.confirm()
		if mode != "":
			# Another panel opens before the closing begins.
			GameCloser.note_front()
			eq(GameCloser._front.get("pid"), other, "the next panel names what is in front then")
			GameCloser.close()
			eq([OS.is_process_running(named), OS.is_process_running(other)], [false, true], "only that one ends")
		else:
			OS.kill(named)
			GameCloser._gone([named] as Array[int], 5.0)
		GameCloser.close()
		eq(OS.is_process_running(other), true, "and when it is gone, nothing does, " + where)
		OS.kill(other)
	for key: String in was:
		OS.set_environment(key, was[key])
	GameCloser._front = {}
	GameCloser._ends = {}
	wipe(dir)


func steam_shelf() -> void:
	var entry := func(n: int, id: int, exe: String) -> PackedByteArray:
		var b := PackedByteArray([0]) + str(n).to_utf8_buffer() + PackedByteArray([0, 2]) + "appid".to_utf8_buffer() + PackedByteArray([0, 0, 0, 0, 0])
		b.encode_u32(b.size() - 4, id)
		return b + PackedByteArray([1]) + "Exe".to_utf8_buffer() + PackedByteArray([0]) + exe.to_utf8_buffer() + PackedByteArray([0, 0]) + "tags".to_utf8_buffer() + PackedByteArray([0, 8, 8])
	var data: PackedByteArray = PackedByteArray([0]) + "shortcuts".to_utf8_buffer() + PackedByteArray([0]) + entry.call(0, 3000000001, "\"/home/me/other\"") + entry.call(1, 4137619301, "\"/home/me/uchii\"") + PackedByteArray([8, 8])
	eq(SteamShelf.shortcuts(data, "/home/me/uchii"), ["4137619301"] as Array[String], "our shortcut")
	eq(SteamShelf.shortcuts(data, "/var/home/me/uchii"), ["4137619301"] as Array[String], "home by its other name")
	eq(SteamShelf.shortcuts(data, "/home/me/uchi"), [] as Array[String], "not ours")
	for cut in data.size():
		SteamShelf.shortcuts(data.slice(0, cut), "/home/me/uchii")
	eq(SteamShelf.shortcuts(PackedByteArray(), "/x"), [] as Array[String], "no file")
	var root := OS.get_user_data_dir() + "/test_shelf"
	wipe(root)
	var config := root + "/userdata/1/config"
	DirAccess.make_dir_recursive_absolute(config + "/grid")
	var put := func(path: String, d: PackedByteArray) -> void:
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_buffer(d)
		f.close()
	put.call(config + "/shortcuts.vdf", data)
	eq([GameModeStart.number([root] as Array[String], "/home/me/uchii"), GameModeStart.number([root + "/none", root] as Array[String], "/home/me/x")], ["17770939581126934528", ""], "how Steam opens it, and only when it is there")
	put.call(config + "/grid/4137619301_hero.jpg", "mine".to_utf8_buffer())
	var dress := func() -> int: return SteamShelf.dress([root, root] as Array[String], "/home/me/uchii", root + "/notes.txt")
	eq(dress.call(), 3, "all but the banner the player chose")
	eq(Array(DirAccess.get_files_at(config + "/grid")), ["4137619301.png", "4137619301_hero.jpg", "4137619301_logo.png", "4137619301p.png"], "named as Steam wants them")
	eq(FileAccess.get_sha256(config + "/grid/4137619301p.png"), FileAccess.get_sha256("res://steam/cover.png"), "the file itself")
	eq(dress.call(), 0, "nothing to do the second time")
	DirAccess.remove_absolute(config + "/grid/4137619301_logo.png")
	put.call(config + "/grid/4137619301p.png", "mine".to_utf8_buffer())
	eq(dress.call(), 0, "what the player removed or replaced stays so")
	if not WindowsEmulators.is_here():
		eq(OS.execute("sh", ["-c", "sha256sum -c %s/notes.txt 2>/dev/null | grep -c OK" % root]), 0, "notes that sha256sum reads")
	wipe(root)


func places() -> void:
	var none: Array[HomeWidget] = []
	var at := {"a": Vector2i(0, 0), "b": Vector2i(3, 1), "c": Vector2i(1, 0)}
	eq(drawn(HomeLayout.arrange(keys(3), none, 2, 5, at)), "ac.../...b.", "each game where it was put, gaps and all")
	eq(drawn(HomeLayout.arrange(["c", "b", "a"] as Array[String], none, 2, 5, at)), "ca.../...b.", "whatever order they come in")
	eq(drawn(HomeLayout.arrange(keys(5), none, 2, 5, at)), "ac..d/...be", "new games come after the last one")
	at.erase("b")
	eq(drawn(HomeLayout.arrange(["a", "c"] as Array[String], none, 2, 5, at)), "ab.../.....", "one that is gone leaves a gap")
	at = {"a": Vector2i(0, 0), "b": Vector2i(0, 1), "c": Vector2i(1, 0), "d": Vector2i(1, 1), "e": Vector2i(2, 0)}
	var w := widget("clock", "M", {2: Vector2i(0, 0)})
	var one: Array[HomeWidget] = [w]
	var over := HomeLayout.arrange(keys(5), one, 2, 5, at)
	eq([over.find(HomeLayout.GAME, 1).rect.position, over.find(HomeLayout.GAME, 3).rect.position, over.find(HomeLayout.GAME, 4).rect.position], [Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 0)], "moves only the ones under it")
	w.cells = {2: Vector2i(3, 0)}
	eq(drawn(HomeLayout.arrange(keys(5), one, 2, 5, at)), "ace00/bd...", "and they return when it leaves")
	eq(over.rank(1) < over.rank(4), true, "counted from the top left")

	var p := HomePlaces.new()
	eq([p.is_empty(), p.order(keys(3))], [true, [0, 1, 2] as Array[int]], "nothing arranged yet")
	p.keep(2, {"a": Vector2i(4, 0), "b": Vector2i(0, 1), "c": Vector2i(0, 0)})
	eq(p.order(keys(4)), [2, 1, 0, 3] as Array[int], "another number of rows takes the order")
	eq([p.add_new(2, {"a": Vector2i(9, 0), "d": Vector2i(5, 0)}), p.of(2).a, p.of(2).d], [true, Vector2i(4, 0), Vector2i(5, 0)], "a new game is noted, the others are left")
	p.keep(2, {"a": Vector2i(1, 1)})
	eq(p.of(2).d, Vector2i(5, 0), "a game that is away keeps its place")
	p.keep(3, {"a": Vector2i(2, 2)})
	var by_hand := p.write()
	p.start_over(2, {"a": Vector2i(0, 0)}, [{2: Vector2i(3, 0)}])
	p.start_over(2, {"a": Vector2i(0, 1)}, [])
	eq([p.has(3), p.can_undo()], [false, true], "filling goes for every number of rows")
	var c := ConfigFile.new()
	c.set_value("home", "places", p.write())
	var d := ConfigFile.new()
	d.parse(c.encode_to_text())
	p = HomePlaces.read(d.get_value("home", "places"))
	eq([p.of(2).a, p.can_undo()], [Vector2i(0, 1), true], "it all survives the settings file")
	eq(p.undo(), [{2: Vector2i(3, 0)}], "and the widgets with it")
	eq([p.write(), p.can_undo()], [by_hand, false], "twice, one step back")
	eq(HomePlaces.read({"levels": {2: {"a": Vector2i(0, 7), "b": 3, 4: Vector2i.ZERO}, 9: {}, "x": 1}, "last": "y", "before": 3}).is_empty(), true, "nonsense is left out")


func grid() -> void:
	var art := Art.new()
	var g := PocketGrid.new(art)
	g.size = Vector2(1280, 330)
	for n: String in ["1", "2", "3", "4"]:
		g.games.append(game("steam", n))
	var clock := widget("clock", "M", {2: Vector2i(5, 0)})
	g.widgets = [clock] as Array[HomeWidget]
	g.rebuild()
	eq(drawn(g.layout).left(7), "ac...00", "the grid lays out")
	g.places.keep(2, g.places_now())
	var added := widget("surprise", "S", {2: Vector2i(1, 0)})
	g.widgets.append(added)
	g.held = added
	g.rebuild()
	eq(g.focus_key(), added, "a new widget is in hand at once")
	eq([g.shift(Vector2i.LEFT), added.cells[2], g.shift(Vector2i.LEFT)], [true, Vector2i(0, 0), false], "and moves, up to the edge")
	g.held = null
	g.free()
	art.free()


## A grid like `lines`: letters are games, a digit is a widget, "." is empty.
func grid_of(lines: String, sizes: Array, held: String) -> PocketGrid:
	var g := PocketGrid.new(Art.new())
	g.size = Vector2(1280, 330)
	var rows := lines.split("/")
	g.rows = rows.size()
	var at := {}
	var cells := {}
	for y in rows.size():
		for x in rows[y].length():
			var c := rows[y][x]
			if c.is_valid_int() and not cells.has(c):
				cells[c] = Vector2i(x, y)
			elif c != "." and not c.is_valid_int():
				at["steam:" + c] = Vector2i(x, y)
	var letters := at.keys()
	letters.sort()
	for k: String in letters:
		g.games.append(game("steam", k.right(1)))
	for n in sizes.size():
		g.widgets.append(widget("days" if sizes[n] == "XL" else "clock", sizes[n], {g.rows: cells[str(n)]}))
	g.places.keep(g.rows, at)
	g.held = g.widgets[held.to_int()] if held.is_valid_int() else "steam:" + held
	g.rebuild()
	g.focus(g.held)
	return g


## What the grid looks like after what is held moved, as wide as `lines`.
func moved(lines: String, sizes: Array, held: String, ways: Array) -> String:
	var g := grid_of(lines, sizes, held)
	for way: Vector2i in ways:
		if not g.shift(way):
			break
	return shown(g, lines.get_slice("/", 0).length())


func shown(g: PocketGrid, wide: int) -> String:
	var out := "/".join(Array(drawn(g.layout).split("/")).map(func(line: String) -> String: return line.left(wide)))
	g.art.free()
	g.free()
	return out


func moving() -> void:
	const L := Vector2i.LEFT
	const D := Vector2i.DOWN
	const RT := Vector2i.RIGHT
	eq(moved("abc/def", [], "a", [RT]), "bac/def", "a game trades places with the next one")
	eq(moved("abc/def", [], "a", [RT, RT]), "bca/def", "and with each one it passes")
	eq(moved("abc/def", [], "a", [RT, RT, L, L]), "abc/def", "back the same way, everything is as it was")
	eq(moved("abc/def", [], "a", [D]), "dbc/aef", "up and down too")
	eq(moved("ab./cde", [], "b", [RT]), "a.b/cde", "an empty slot is only left behind")
	eq(moved("a00b/c00d", ["L"], "a", [RT]), "00ab/00cd", "a large widget steps to the other side of it")
	eq(moved("a00b/c00d", ["L"], "a", [RT, L]), "a00b/c00d", "and back")
	eq(moved("00ab/00cd", ["L"], "0", [RT]), "a00b/c00d", "a widget trades with what is beside it")
	eq(moved("00ab/cdef", ["M"], "0", [RT, RT]), "ab00/cdef", "a wide one leaves the other row alone")
	eq(moved("00a/bcd", ["M"], "0", [D]), "bca/00d", "and goes up and down")
	eq(moved("0011a/bcdef", ["M", "M"], "0", [RT]), "1100a/bcdef", "two widgets trade places")
	eq(moved("0011a/bc11d", ["M", "L"], "0", [RT]), "1100a/11bcd", "a wide one passes a large one")
	eq(moved("1100a/11bcd", ["M", "L"], "0", [L]), "0011a/bc11d", "from the other side")
	eq(moved("a00/b11", ["M", "M"], "a", [RT]), "00a/b11", "each row by itself")
	# Whatever is tried, on any number of rows: no game is lost or covered.
	for one: Array in [["00a11b/00cd2e", ["L", "M", "S"]], ["a0b1cde", ["S", "L"]], ["000ab11/000cd11/efghijk", ["M", "S"]]]:
		for held: String in ["a", "b", "c", "0", "1"]:
			var tried := grid_of(one[0], one[1], held)
			var before := tried.games.size()
			seed(7)
			var whole := true
			for i in 60:
				tried.shift([L, RT, D, Vector2i.UP][randi() % 4])
				var cells := {}
				for spot in tried.layout.spots:
					if spot.kind == HomeLayout.GAME:
						cells[spot.rect.position] = true
						whole = whole and tried.places.of(tried.rows)[tried.games[spot.n].key()] == spot.rect.position
					elif spot.kind == HomeLayout.WIDGET:
						whole = whole and tried.widgets[spot.n].cells[tried.rows] == spot.rect.position
				whole = whole and cells.size() == before
			eq(whole, true, "60 random steps with %s in %s" % [held, one[0]])
			shown(tried, 6)

	var g := grid_of("abcd/efgh", [], "a")
	g.carry(Vector2i(3, 1))
	eq(shown(g, 4), "hbcd/efga", "a tap trades places with what is there")
	g = grid_of("a00b/c00d", ["L"], "b")
	g.carry(Vector2i(0, 0))
	eq(shown(g, 4), "b00a/c00d", "past a widget too")

	var w: Array[HomeWidget] = [widget("clock", "M", {2: Vector2i(9, 0)}), widget("clock", "S", {2: Vector2i(1, 0)})]
	eq(HomeLayout.tightened(w, 2, 7), [Vector2i(4, 0), Vector2i(1, 0)] as Array[Vector2i], "a far widget comes to the end of the games")
	eq(HomeLayout.tightened(w, 2, 99), [Vector2i(9, 0), Vector2i(1, 0)] as Array[Vector2i], "one among the games stays")


func sorting() -> void:
	var all: Array[Game] = []
	for one: Array in [["Beta", 50, 300, 9], ["alpha", 0, 100, 0], ["Gamma 10", 70, 200, 5], ["Gamma 2", 70, 0, 7]]:
		var g := game("steam", one[0].validate_node_name())
		g.title = one[0]
		g.last_played = one[1]
		g.installed = one[2]
		g.minutes = one[3]
		all.append(g)
	var by := func(what: String, flipped: bool) -> Array: return Array(GameSort.order(all, what, flipped))
	eq([by.call("name", false), by.call("name", true)], [[1, 0, 3, 2], [2, 3, 0, 1]], "by name, both ways")
	eq([by.call("last", false), by.call("last", true)], [[3, 2, 0, 1], [0, 3, 2, 1]], "never played comes last either way")
	eq([by.call("installed", false), by.call("installed", true)], [[0, 2, 1, 3], [1, 2, 0, 3]], "by when they were installed")
	eq(by.call("most", false), [0, 3, 2, 1], "by play time")

	var g := grid_of("abc/def", [], "a")
	g.held = null
	g.games[4].last_played = 9
	g.sort_by = "last"
	g.rebuild()
	eq(g.layout.find(HomeLayout.GAME, 4).rect.position, Vector2i.ZERO, "a sorted grid follows the last game played")
	g.sort_by = GameSort.OWN
	g.rebuild()
	eq(shown(g, 3), "abc/def", "and the player's own order is still there")

	var root := OS.get_user_data_dir() + "/test_dates"
	var dated := game("steam", "1")
	dated.folder = root + "/A $game \"x\""
	DirAccess.make_dir_recursive_absolute(dated.folder)
	var lost := game("steam", "2")
	lost.folder = root + "/nope"
	GameLibrary.date([dated, lost] as Array[Game])
	if not WindowsEmulators.is_here():
		eq([absi(dated.installed - int(Time.get_unix_time_from_system())) < 60, lost.installed], [true, 0], "installed when its folder was made")
	wipe(root)


func holding() -> void:
	var pad := Pad.new()
	var got := []
	pad.pressed.connect(func(a: String) -> void: got.append(a))
	pad.held.connect(func(a: String) -> void: got.append("held " + a))
	pad.moved.connect(func(_w: Vector2i) -> void: got.append("moved"))
	var key := func(code: Key, down: bool) -> void:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = down
		pad._input(e)
	key.call(KEY_ENTER, true)
	key.call(KEY_ENTER, false)
	eq(got, ["accept"], "at once where nothing can be held")
	got.clear()
	pad.can_hold = func(_a: String) -> bool: return true
	key.call(KEY_ENTER, true)
	pad._process(1.0)
	eq(got, [], "otherwise it waits, also after a long frame")
	key.call(KEY_ENTER, false)
	eq(got, ["accept"], "a short press")
	got.clear()
	key.call(KEY_ENTER, true)
	pad._process(0.0)
	pad._process(0.2)
	pad._process(0.3)
	key.call(KEY_ENTER, false)
	eq(got, ["held accept"], "a long one, and letting go is not a press")
	got.clear()
	key.call(KEY_F2, true)
	key.call(KEY_F2, false)
	key.call(KEY_F2, true)
	pad._process(0.0)
	pad._process(0.5)
	key.call(KEY_F2, false)
	eq(got, ["options", "held options"], "the button for more has both as well")
	got.clear()
	pad.can_hold = func(a: String) -> bool: return a == "accept"
	key.call(KEY_F2, true)
	eq(got, ["options"], "at once where only the other can be held")
	pad.can_hold = func(_a: String) -> bool: return true
	key.call(KEY_F2, false)
	got.clear()
	key.call(KEY_ENTER, true)
	key.call(KEY_RIGHT, true)
	key.call(KEY_RIGHT, false)
	pad._process(0.0)
	pad._process(0.5)
	key.call(KEY_ENTER, false)
	eq(got, ["moved"], "moving on meanwhile starts nothing")
	# Anything the player does has to bring back the full frame rate.
	var awake := [0]
	pad.used.connect(func() -> void: awake[0] += 1)
	for e: InputEvent in [InputEventScreenTouch.new(), InputEventScreenDrag.new(), InputEventMouseMotion.new(), InputEventMouseButton.new()]:
		pad._input(e)
	eq(awake[0], 4, "a finger and the mouse wake Uchii too")
	var meant := [0]
	pad.meant.connect(func() -> void: meant[0] += 1)
	pad._input(InputEventMouseMotion.new())
	eq(meant[0], 0, "a pointer that only moves says nothing about the player")
	pad._input(InputEventMouseButton.new())
	eq(meant[0], 1, "a click does")
	pad.free()
	KeyHints.on = false
