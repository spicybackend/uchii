extends "res://tests/by_hand.gd"
## The first setup and doing it again, in the whole of Uchii with made-up games.
## No program is on its PATH, so nothing can really start or be installed.

const KEYS: Array[String] = ["home/rows", "home/places", "home/widgets", "home/sort", "home/last_started", "setup/step", "setup/games", "controls/swap_confirm", "games/hidden", "look/clock_24", "theme_pocket/mode", "theme_pocket/accent", "sound/on", "updates/every", "roms/folders", "roms/left_out"]

var base := OS.get_user_data_dir() + "/test-setup"
var main: Control


func run() -> void:
	t.wipe(base)
	who_is_new()
	when_it_shows()
	for n in 12:
		t.app(base + "/steam", 100 + n, "Game %02d" % n, 4, 1000000 - n)
	for n in 3:
		t.put(base + "/drive/roms/ps2/Made up %d.iso" % n, "")
	var here := {"UCHII_STEAM_DIR": base + "/steam", "UCHII_HEROIC_DIR": base + "/none", "UCHII_EPIC_DIR": base + "/none", "UCHII_XBOX": "off", "UCHII_START": "off" if WindowsEmulators.is_here() else "", "UCHII_ROM_BASES": base + "/drive", "UCHII_REPORTS": "off", "UCHII_SETUP": "on", "PATH": base + "/none", "HOME": base + "/home", "LC_ALL": "", "LC_TIME": "de_DE.UTF-8"}
	var before := {}
	for name_: String in here:
		before[name_] = OS.get_environment(name_)
		OS.set_environment(name_, here[name_])
	await t.process_frame
	t.root.size = Vector2i(1280, 800)
	_clean()
	await through()
	await stopped_and_resumed()
	await skipped()
	await once_more()
	await fresh()
	await nothing_here()
	await after_a_crash()
	Mouse.stop()
	KeyHints.on = false
	_clean()
	for name_: String in before:
		if before[name_] == "":
			OS.unset_environment(name_)
		else:
			OS.set_environment(name_, before[name_])
	t.wipe(base)


func _clean() -> void:
	for key_ in KEYS:
		Prefs.remove(key_)


# ---- who gets it


func who_is_new() -> void:
	var file := base + "/who/settings.cfg"
	var ran := base + "/who/running.json"
	DirAccess.make_dir_recursive_absolute(base + "/who")
	t.eq(SetupStart.is_new(file, ran), true, "nothing was ever kept: a new player")
	t.put(ran, "{}")
	t.eq(SetupStart.is_new(file, ran), false, "Uchii ran here before, without a setting")
	DirAccess.remove_absolute(ran)
	t.put(file + SafeFile.PART, "[look]\n")
	t.eq(SetupStart.is_new(file, ran), false, "settings that are only there under their other name")
	DirAccess.remove_absolute(file + SafeFile.PART)
	t.put(file, "")
	t.eq(SetupStart.is_new(file, ran), false, "an empty file of settings is one")
	if not WindowsEmulators.is_here():
		FileAccess.set_unix_permissions(file, 0)
		t.eq(SetupStart.is_new(file, ran), false, "settings that nobody can read now")
		FileAccess.set_unix_permissions(file, FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER)
		DirAccess.remove_absolute(file)
		FileAccess.set_unix_permissions(base + "/who", 0)
		t.eq(SetupStart.is_new(file, ran), false, "a folder that nobody can look into")
		FileAccess.set_unix_permissions(base + "/who", FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER | FileAccess.UNIX_EXECUTE_OWNER)


func when_it_shows() -> void:
	Prefs.write("sound/on", true)
	Prefs.remove("setup/step")
	t.eq(SetupStart.wanted("", []), "", "who has settings never sees it by itself")
	t.eq(SetupStart.wanted("on", []), "hello", "unless it is asked for")
	Prefs.write("setup/step", "look")
	t.eq(SetupStart.wanted("", []), "look", "one that was begun goes on")
	t.eq(SetupStart.wanted("off", []), "", "turned off")
	for word in SetupStart.OTHERS:
		t.eq(SetupStart.wanted("on", [word]), "", "never with " + word)
	Prefs.write("setup/step", "from a later version")
	t.eq(SetupStart.wanted("", []), "", "a step this version does not have")
	Prefs.remove("setup/step")


# ---- helpers


func _start() -> void:
	main = load("res://src/main.gd").new()
	main.set_anchors_preset(Control.PRESET_FULL_RECT)
	t.root.add_child(main)
	KeyHints.on = false


func _settled() -> void:
	for i in 900:
		await t.process_frame
		if main.state == main.HOME and main._roms.ready_once and not main._scanning:
			break
	await wait(0.1)


## Not while it still looks: that would call a page that is gone.
func _end() -> void:
	await _settled()
	main.free()
	await t.process_frame


func _walk() -> SetupWalk:
	return main._layers[-1] as SetupWalk if not main._layers.is_empty() else null


func _at() -> String:
	return _walk().step if _walk() else ""


func _press(which: JoyButton) -> void:
	button(which)
	await t.process_frame
	await t.process_frame


func _past_hello() -> void:
	await _press(JOY_BUTTON_A)
	await wait(SetupWalk.DEAF / 1000.0 + 0.05)


static func _kept() -> String:
	return SafeFile.read(Prefs.FILE)


# ---- the first time


func through() -> void:
	# As a new player who got no further.
	Prefs.write("setup/step", "hello")
	_start()
	t.eq([_at(), Prefs.read("setup/step")], ["hello", "hello"], "it is there at once, and the next start would go on here")
	await _press(JOY_BUTTON_X)
	t.eq(_at(), "hello", "other buttons do nothing there")
	await _press(JOY_BUTTON_B)
	t.eq([_at(), Prefs.read("controls/swap_confirm")], ["games", true], "the button on the right says yes from now on")
	t.eq(Prefs.read(SystemStatus.PREF), true, "the clock is that of the system")
	await _press(JOY_BUTTON_B)
	t.eq(_at(), "games", "the same press does not press something on the next page too")
	await wait(SetupWalk.DEAF / 1000.0 + 0.05)
	t.eq([_walk()._on, _walk().here().item()], ["buttons", "next"], "the ring is on Next")
	await _settled()
	t.eq(_walk().part.title(), "15 games found", "what is found later counts too")
	t.eq(Prefs.read("home/places"), null, "no game has a fixed place yet")
	# Turned off at its row.
	_walk().be_on("stores", "steam")
	await _press(JOY_BUTTON_B)
	t.eq([GameLibrary.is_hidden("steam"), _walk().part.title()], [true, "3 games found"], "a store can be left out")
	t.eq([_walk()._on, _walk().here().item()], ["stores", "steam"], "and the ring stays there")
	t.eq(Prefs.read("home/places"), null, "still no places")
	await _press(JOY_BUTTON_RIGHT_SHOULDER)
	t.eq([_at(), _walk().part.title()], ["emulators", "1 emulator is missing"], "a game has no emulator")
	t.eq(main._queue.is_busy(), false, "nothing is installed by looking")
	# It gets here while the player is on the page.
	main._roms.installed["pcsx2"] = {"kind": "program", "at": "/pcsx2"}
	main._roms.changed.emit()
	await wait(0.05)
	t.eq(_at(), "emulators", "the page stays when nothing is missing any more")
	for to: String in ["look", "buttons", "accounts", "ready"]:
		await _press(JOY_BUTTON_RIGHT_SHOULDER)
		t.eq([_at(), Prefs.read("setup/step")], [to, to], "on to " + to)
		if to == "buttons":
			t.eq(main._buttons.learning, true, "the buttons only light up")
		if to == "accounts":
			t.eq([main._buttons.learning, _walk().part._accounts != null], [false, true], "the page for the phone runs here")
	t.eq(_walk().part is ReadyPart, true, "the last page")
	t.eq(_walk().find_children("*", "AccountsDesk", true, false).size(), 0, "and the page for the phone is closed")
	t.eq([Prefs.read("updates/every"), GameModeStart.is_on()], ["off", false], "nothing that needs a yes is on")
	await _press(JOY_BUTTON_RIGHT_SHOULDER)
	t.eq(_at(), "ready", "only the button ends it")
	await _press(JOY_BUTTON_B)
	t.eq([main._layers.size(), Prefs.read("setup/step"), Prefs.read("setup/games")], [0, "", 3], "it is over")
	_no_gaps("a store that was turned off")
	t.eq(SetupStart.wanted("", []), "", "and does not come back")
	await _end()
	_clean()


## The places are fixed now, and are those of the games that show.
func _no_gaps(why: String) -> void:
	t.eq(Prefs.read("home/places") != null, true, why + ": every game has its place now")
	var kept: Dictionary = Prefs.read("home/places").levels[main._rows] if Prefs.read("home/places") else {}
	var shown: Array = main.games.map(func(g: Game) -> String: return g.key())
	t.eq(kept.keys().filter(func(k: String) -> bool: return k not in shown), [], why + ": nothing that is hidden has a place")
	var cells := kept.values()
	var most := 0
	for c: Vector2i in cells:
		most = maxi(most, c.x)
	t.eq(most < 12, true, why + ": and there is no gap before them")


func stopped_and_resumed() -> void:
	_start()
	await _past_hello()
	await _settled()
	_walk().be_on("stores", "steam")
	await _press(JOY_BUTTON_A)
	await _press(JOY_BUTTON_RIGHT_SHOULDER)
	await _press(JOY_BUTTON_RIGHT_SHOULDER)
	t.eq(_at(), "look", "as far as the look")
	await _press(JOY_BUTTON_LEFT_SHOULDER)
	t.eq(_at(), "emulators", "and back one")
	await _press(JOY_BUTTON_RIGHT_SHOULDER)
	await _end()
	OS.set_environment("UCHII_SETUP", "")
	t.eq(Prefs.read("home/places"), null, "closed in the middle: no places were kept")
	_start()
	t.eq([_at(), GameLibrary.is_hidden("steam")], ["look", true], "the next start goes on there, with what was chosen")
	await _settled()
	t.eq(Prefs.read("home/places"), null, "and there are no places yet")
	await _press(JOY_BUTTON_START)
	t.eq([main._layers.size(), Prefs.read("setup/step")], [0, ""], "then skipped")
	_no_gaps("closed in the middle")
	await _end()
	_start()
	t.eq(main._layers.size(), 0, "the start after that is as ever")
	await _end()
	OS.set_environment("UCHII_SETUP", "on")
	_clean()


func skipped() -> void:
	Prefs.write("setup/step", "hello")
	_start()
	await _press(JOY_BUTTON_START)
	t.eq([main._layers.size(), main._setup.is_first], [0, false], "skipped before anything was found")
	t.eq(Prefs.read(SystemStatus.PREF), true, "the clock is that of the system then too")
	await _settled()
	t.eq([main.games.size(), Prefs.read("home/places") != null], [13, true], "the games come, and get their places")
	for at_step: String in SetupStart.STEPS.slice(1, -1):
		main._setup.step = at_step
		main._setup.is_first = true
		main._setup.begin()
		await _press(JOY_BUTTON_START)
		if at_step == "buttons":
			# It may be the first half of the two that are held.
			await t.process_frame
		t.eq([main._layers.size(), Prefs.read("setup/step"), main._buttons.learning], [0, "", false], "skipped at " + at_step)
	await _end()
	_clean()


# ---- again


func once_more() -> void:
	OS.set_environment("UCHII_SETUP", "off")
	_start()
	await _settled()
	Prefs.write("theme_pocket/accent", "orange")
	Prefs.write("updates/every", "day")
	Prefs.write("controls/swap_confirm", true)
	var was := _kept()
	main._open_settings("help", "again")
	main._settings.help.set_up_again.call()
	var page := main._layers[-1] as SetupAgain
	t.eq(page != null, true, "the page opens")
	for part in SetupAgain.PARTS:
		t.eq([page.part.id, page.part.is_open], [part, false], "looked at: " + part)
		await _press(JOY_BUTTON_DPAD_DOWN)
		if page._on != "list":
			break
	t.eq(_kept(), was, "looking at every part changes nothing")
	page.be_on("all", "all")
	await _press(JOY_BUTTON_B)
	t.eq(_at(), "hello", "through all of it")
	await _press(JOY_BUTTON_B)
	await wait(SetupWalk.DEAF / 1000.0 + 0.05)
	for i in 8:
		if _at() in ["", "ready"]:
			break
		await _press(JOY_BUTTON_RIGHT_SHOULDER)
	t.eq([_at(), _kept()], ["ready", was], "going through all of it changes no setting")
	await _press(JOY_BUTTON_START)
	t.eq(main._layers[-1], page, "leaving goes back to the page")
	page.be_on("list", "look")
	await _press(JOY_BUTTON_A)
	t.eq(main._layers[-1] is SettingsPage, true, "and back from there to the settings")
	t.eq(main._layers[-1]._list.current().id, "again", "on the row it came from")
	await _end()
	_clean()


func fresh() -> void:
	_start()
	await _settled()
	Prefs.write("theme_pocket/accent", "orange")
	Prefs.write("home/rows", 3)
	Prefs.write("home/widgets", [])
	main._rows = 3
	main._widgets.clear()
	main._build()
	main._setup.again()
	main._setup._ask_fresh()
	var ask := main._layers[-1] as SetupFresh
	t.eq([ask._on, ask.here().item()], ["buttons", "keep"], "the ring is on the button that keeps all")
	var was := _kept()
	await _press(JOY_BUTTON_A)
	t.eq([main._layers[-1] is SetupAgain, _kept()], [true, was], "it keeps all")
	main._setup._ask_fresh()
	ask = main._layers[-1]
	ask.be_on("buttons", "fresh")
	await _press(JOY_BUTTON_A)
	t.eq([_at(), Prefs.read("theme_pocket/accent"), Prefs.read("home/rows"), Prefs.read("home/widgets")], ["hello", Prefs.DEFAULTS["theme_pocket/accent"], 3, []], "without ticks the home screen stays")
	t.eq([main._rows, main._widgets.size(), Prefs.read("setup/step")], [3, 0, "hello"], "also the one in use")
	await wait(SetupWalk.DEAF / 1000.0)
	main._setup._ask_fresh()
	ask = main._layers[-1]
	ask.be_on("goes", "home")
	await _press(JOY_BUTTON_A)
	ask.be_on("buttons", "fresh")
	await _press(JOY_BUTTON_A)
	t.eq([_at(), main._layers.size(), Prefs.read("home/rows"), main._rows, main._widgets.size()], ["hello", 1, 2, 2, HomeWidget.first_ones().size()], "ticked, it is as for a new player")
	await _settled()
	t.eq([Prefs.read("home/places"), Prefs.read("home/widgets")], [null, null], "and nothing wrote the old one back")
	await _press(JOY_BUTTON_START)
	_no_gaps("after starting fresh")
	await _end()
	_clean()
	OS.set_environment("UCHII_SETUP", "on")


## Nothing else opens by itself until the setup is over.
func after_a_crash() -> void:
	OS.set_environment("UCHII_REPORTS", "https://abc123@127.0.0.1/1")
	OS.set_environment("UCHII_SETUP", "")
	var was := Problems.before
	Problems.before = "crash"
	Prefs.write("setup/step", "look")
	_start()
	t.eq([Reports.is_possible(), _at(), main._layers.size()], [true, "look", 1], "the question about the crash waits")
	await _press(JOY_BUTTON_START)
	t.eq([main._layers.size(), not main._layers.is_empty() and main._layers[-1] is UchiiMenu], [1, true], "and comes once the setup is over")
	await _end()
	Problems.before = was
	OS.set_environment("UCHII_REPORTS", "off")
	_clean()


func nothing_here() -> void:
	OS.set_environment("UCHII_STEAM_DIR", base + "/none")
	OS.set_environment("UCHII_ROM_BASES", base + "/none")
	_start()
	await _past_hello()
	await _settled()
	t.eq([_at(), _walk().part.title()], ["games", "No games yet"], "nothing was found")
	t.eq(_walk().part.buttons()[0].text, SetupWords.WITHOUT, "the button says so")
	t.eq(_walk()._names().has("emulators"), false, "no step for emulators")
	await _press(JOY_BUTTON_RIGHT_SHOULDER)
	t.eq(_at(), "look", "it is left out")
	await _press(JOY_BUTTON_LEFT_SHOULDER)
	t.eq(_at(), "games", "on the way back too")
	await _end()
	_clean()
