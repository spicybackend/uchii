extends "res://tests/by_hand.gd"
## The first setup and doing it again, in the whole of Uchii with made-up games.
## No program is on its PATH, so nothing can really start or be installed.

const KEYS: Array[String] = ["home/rows", "home/places", "home/widgets", "home/sort", "home/last_started", "setup/step", "setup/games", "controls/swap_confirm", "games/hidden", "look/clock_24", "theme_pocket/mode", "theme_pocket/accent", "controls/uchii_button", "controls/uchii_button_others", "controls/uchii_button_pads", "sound/on", "updates/every", "roms/folders", "roms/left_out"]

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
	# Whatever is installed on the computer that runs this.
	Emulators.stand_in = {}
	var possible := FlatpakInstall._possible
	FlatpakInstall._possible = 0
	var said := SystemClock._said
	var task := SystemClock._task
	if WindowsEmulators.is_here():
		SystemClock.is_24()
		SystemClock._said = "    sShortTime    REG_SZ    HH:mm"
	await t.process_frame
	t.root.size = Vector2i(1280, 800)
	_clean()
	await through()
	await stopped_and_resumed()
	await skipped()
	await once_more()
	await fresh()
	await clock_once()
	await two_at_once()
	await first_places()
	await could_not_write()
	await button_keyboard()
	await button_pad()
	await button_again()
	await button_handheld()
	await one_link()
	await nothing_here()
	await after_a_crash()
	keys_told()
	outcomes()
	Mouse.stop()
	KeyHints.on = false
	_clean()
	Emulators.stand_in = null
	FlatpakInstall._possible = possible
	if task != SystemClock.ASKED and WindowsEmulators.is_here():
		SystemClock._said = said
		SystemClock._task = -1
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
	var dir := base + "/who"
	DirAccess.make_dir_recursive_absolute(dir)
	t.eq(SetupStart.is_new(dir), true, "nothing was ever kept: a new player")
	t.put(dir + "/logs/godot.log", "x")
	t.put(dir + "/shader_cache/one/two.cache", "x")
	t.put(dir + "/vulkan/pipelines.cache", "x")
	t.put(dir + "/steam_art.txt", "x")
	t.eq(SetupStart.is_new(dir), true, "what is there before the first start does not count")
	for name_: String in ["running.json", "settings.cfg", "settings.cfg.new", "accounts.cfg", "accounts.cfg.new", "play_log.json", "rom_plays.json", "romm/saves.json", "saves/snes/saves/a.srm", "emulators/pcsx2/a.ini", ".something"]:
		t.put(dir + "/" + name_, "")
		t.eq(SetupStart.is_new(dir), false, "somebody used Uchii here: " + name_)
		DirAccess.remove_absolute(dir + "/" + name_)
		if name_.contains("/"):
			t.wipe(dir + "/" + name_.get_slice("/", 0))
	if not WindowsEmulators.is_here():
		t.put(dir + "/settings.cfg", "")
		FileAccess.set_unix_permissions(dir + "/settings.cfg", 0)
		t.eq(SetupStart.is_new(dir), false, "settings that nobody can read now")
		DirAccess.remove_absolute(dir + "/settings.cfg")
		FileAccess.set_unix_permissions(base + "/who", 0)
		t.eq(SetupStart.is_new(dir), false, "a folder that nobody can look into")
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


## `{ setting: [before, now] }` of those that differ.
static func _differs(was: String) -> Dictionary:
	var all := [ConfigFile.new(), ConfigFile.new()]
	all[0].parse(was)
	all[1].parse(_kept())
	var out := {}
	for c: ConfigFile in all:
		for s in c.get_sections():
			for k in c.get_section_keys(s):
				var two := all.map(func(one: ConfigFile) -> Variant: return one.get_value(s, k, null))
				if two[0] != two[1]:
					out[s + "/" + k] = two
	return out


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
	# On a busy computer a picture can take longer than that.
	_walk()._deaf_until += 60000
	await _press(JOY_BUTTON_B)
	t.eq(_at(), "games", "the same press does not press something on the next page too")
	_walk()._deaf_until -= 60000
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
			t.eq(main._buttons.finding, true, "the buttons only light up")
		if to == "accounts":
			t.eq([main._buttons.finding, _walk().part._accounts != null], [false, true], "the page for the phone runs here")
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
		t.eq([main._layers.size(), Prefs.read("setup/step"), main._buttons.finding], [0, "", false], "skipped at " + at_step)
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
	t.eq(_differs(was), {}, "looking at every part changes nothing")
	page.be_on("all", "all")
	await _press(JOY_BUTTON_B)
	t.eq(_at(), "hello", "through all of it")
	await _press(JOY_BUTTON_B)
	await wait(SetupWalk.DEAF / 1000.0 + 0.05)
	for i in 8:
		if _at() in ["", "ready"]:
			break
		await _press(JOY_BUTTON_RIGHT_SHOULDER)
	t.eq([_at(), _differs(was)], ["ready", {}], "going through all of it changes no setting")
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
	t.eq([main._layers[-1] is SetupAgain, _differs(was)], [true, {}], "it keeps all")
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


# ---- what a review found


## Hello again, after another clock was chosen and Uchii was closed.
func clock_once() -> void:
	OS.set_environment("UCHII_SETUP", "")
	Prefs.write(SystemStatus.PREF, false)
	Prefs.write("setup/step", "hello")
	_start()
	await _past_hello()
	t.eq([_at(), Prefs.read(SystemStatus.PREF)], ["games", false], "the clock the player chose stays")
	await _end()
	_clean()


# ---- the button for the quick settings


## On that step, with the controller `pad` and nothing else. Empty is none.
func _at_buttons(pad: Dictionary) -> ButtonsPart:
	_start()
	await _settled()
	_connect(pad)
	_walk()._to("buttons")
	await t.process_frame
	return _walk().part as ButtonsPart


func _connect(pad: Dictionary) -> void:
	var d: SetupDesk = main._setup.desk
	d._pad = pad
	d._pad_id = pad.get("id", "")
	# Nobody looks what is really connected.
	d._pad_at = Time.get_ticks_msec() + 10000000


func button_keyboard() -> void:
	var p: ButtonsPart = await _at_buttons({})
	t.eq([p.title(), ButtonsPart.name_of(p.desk), _walk()._places.map(func(one: SetupPlace) -> String: return one.id)], [SetupWords.ONE_KEY, "F1", ["buttons"]], "with a keyboard only it is a key, and there is nothing to choose")
	key(KEY_F1)
	await t.process_frame
	t.eq([_at(), p._tried, main._layers.size()], ["buttons", true, 1], "the key says that it is the one, and opens nothing")
	_connect({"id": "045e:0b12", "name": "Xbox One"})
	p.changed.emit()
	await t.process_frame
	t.eq([p.title(), ButtonsPart.name_of(p.desk), _walk()._places.any(func(one: SetupPlace) -> bool: return one is SetupPicker)], [SetupWords.TWO_BUTTONS, PanelHold.both_name(), true], "a controller that comes later has the choices")
	await _end()
	_clean()


## On the one page to do it again.
func button_again() -> void:
	var listens := ButtonPicker.can_listen
	ButtonPicker.can_listen = true
	OS.set_environment("UCHII_SETUP", "off")
	_start()
	await _settled()
	_connect({})
	var again := SetupAgain.new(main._setup.desk)
	main._open(again)
	again.be_on("list", "buttons")
	again._follow()
	t.eq([again.part is ButtonsPart, main._buttons.finding, again.keeps("quick")], [true, false, false], "only looked at, it listens to nothing")
	_connect({"id": "045e:0b12", "name": "Xbox One"})
	again.part.changed.emit()
	again._enter_part()
	t.eq([again._on, main._buttons.finding, again.keeps("quick")], ["choices", true, true], "inside it, what is tried opens nothing")
	again.move(Vector2i.DOWN)
	t.eq([again.here().item(), again.part._picker.columns], [ButtonPicker.ANOTHER, 2], "the choices stand in two columns")
	again.press("back")
	t.eq([again._on, main._buttons.finding], ["list", false], "and back to the list")
	ButtonPicker.can_listen = listens
	await _end()
	OS.set_environment("UCHII_SETUP", "on")
	_clean()


func button_pad() -> void:
	const ID := "2dc8:6012"
	var listens := ButtonPicker.can_listen
	ButtonPicker.can_listen = true
	var p: ButtonsPart = await _at_buttons({"id": ID, "name": "8BitDo Ultimate 2"})
	t.eq(p._picker.items(), [PanelHold.BOTH, PanelHold.GUIDE, ButtonPicker.ANOTHER, UchiiButton.OFF], "nothing about other controllers in the first setup")
	await _press(JOY_BUTTON_DPAD_UP)
	t.eq([_walk()._on, Prefs.read(UchiiButton.OTHERS)], ["choices", PanelHold.BOTH], "up from Next are the choices, and being there changes nothing")
	_walk().be_on("choices", PanelHold.GUIDE)
	await _press(JOY_BUTTON_A)
	t.eq([Prefs.read(UchiiButton.OTHERS), UchiiButton.has_own(ID), p.title(), _walk()._on], [PanelHold.GUIDE, false, SetupWords.ONE_BUTTON, "choices"], "a choice counts for every controller, and the ring stays")
	_walk().be_on("choices", ButtonPicker.ANOTHER)
	await _press(JOY_BUTTON_A)
	t.eq([main._layers.size(), main._layers[-1] is ButtonFinder], [2, true], "another one is pressed")
	# InputPlumber, the clock or a theme can have the page drawn anew meanwhile.
	Prefs.write("controls/icons_colour", true)
	main._layers[0].update()
	await t.process_frame
	var finder: ButtonFinder = main._layers[-1]
	finder._answer = ButtonAnswer.on_pad({"id": ID, "name": "8BitDo Ultimate 2", "own": false, "copy": false, "keys": ""}, [306])
	finder._state = "answer"
	finder._choose(0)
	await t.process_frame
	t.eq([_at(), UchiiButton.of_pad(ID), ButtonsPart.name_of(p.desk), p._picker._used()], ["buttons", "key:306", "Extra button 1", ButtonPicker.ANOTHER], "what was pressed is used, and the page shows it")
	t.eq(Prefs.read(UchiiButton.OTHERS), PanelHold.GUIDE, "the others do not have that button")
	p._heard({"id": ID, "own": false, "copy": false}, 306, true)
	t.eq(p._tried, true, "pressing it says so")
	_walk().be_on("choices", PanelHold.BOTH)
	await _press(JOY_BUTTON_A)
	t.eq([UchiiButton.of_pad(ID), UchiiButton.has_own(ID), p._tried], [PanelHold.BOTH, false, false], "a plain choice takes the place of the one that was pressed")
	# The last one is taken away.
	_connect({"id": ID, "name": "Xbox One"})
	p.changed.emit()
	_connect({})
	p.changed.emit()
	await t.process_frame
	await t.process_frame
	t.eq([is_instance_valid(p._picker), p.title()], [true, SetupWords.ONE_KEY], "without a controller the choices are only put away")
	_connect({"id": ID, "name": "Xbox One"})
	p.changed.emit()
	await t.process_frame
	t.eq(p._picker.is_inside_tree(), true, "and are back with the next one")
	# Menu is the first half of the two, and leaves only once it is let go.
	var down := InputEventJoypadButton.new()
	down.button_index = JOY_BUTTON_START
	down.pressed = true
	t.root.push_input(down)
	await t.process_frame
	t.eq(_at(), "buttons", "Menu that is still down leaves nothing")
	down = down.duplicate()
	down.pressed = false
	t.root.push_input(down)
	await t.process_frame
	await t.process_frame
	t.eq(main._layers.size(), 0, "let go, it skips the rest")
	Prefs.remove("controls/icons_colour")
	ButtonPicker.can_listen = listens
	await _end()
	_clean()


func button_handheld() -> void:
	var listens := ButtonPicker.can_listen
	ButtonPicker.can_listen = true
	var backs := UchiiButton.backs
	_start()
	await _settled()
	var b: ButtonMap = main._buttons
	# Nobody asks InputPlumber about this one: it would say no, sooner or later.
	while b._busy:
		await t.process_frame
	b._busy = true
	b._devices.append("x")
	b._names = {"x": "Lenovo Legion Go"}
	UchiiButton.backs = ["LeftPaddle1"]
	_walk()._to("buttons")
	await t.process_frame
	var p := _walk().part as ButtonsPart
	# The map itself is another test's.
	p.desk.use_controls = func() -> void: pass
	b.how = "set"
	t.eq([p._picker.items()[0], p._tip()], ["right", ["Legion R", SetupWords.TRY]], "the usual one, to be tried")
	p._input(_sent(KEY_F14))
	t.eq(p._tip()[1], SetupWords.NOT_IT % "Legion L", "the other one is not it")
	p._input(_sent(KEY_F13))
	t.eq([p._tip()[1], p._is_it(), p.press("menu")], [SetupWords.TRIED, true, true], "that one is, and leaves nothing")
	_walk().be_on("choices", "menu")
	_walk().press("accept")
	t.eq([UchiiButton.on_handheld(), ButtonsPart.name_of(p.desk), p._tip()[1]], ["menu", ButtonIcons.word("menu"), SetupWords.TRY], "another choice has to be tried anew")
	await _press(JOY_BUTTON_START)
	t.eq([_at(), p._tip()[1]], ["buttons", SetupWords.TRIED], "Menu is tried then, and skips nothing")
	_walk().be_on("choices", "right")
	_walk().press("accept")
	await _press(JOY_BUTTON_START)
	t.eq(_at(), "", "and skips again once it has nothing to do with it")
	Prefs.write(UchiiButton.HANDHELD, "menu")
	main._setup.step = "buttons"
	main._setup.is_first = true
	main._setup.begin()
	await t.process_frame
	p = _walk().part as ButtonsPart
	p._for_other = ""
	UchiiButton.choose_for("2dc8:6012", "8BitDo Ultimate 2", "key:306")
	p._chose()
	t.eq([p._tip(), UchiiButton.on_handheld()], [["8BitDo Ultimate 2", SetupWords.FOR_OTHER], "menu"], "a button of another controller is for that one, and the page says so")
	b.how = "failed"
	p._start_over()
	t.eq(p._tip()[1], SetupWords.NOT_SET, "nothing sounds as if it worked")
	for use: String in ["right", "left", "menu", "view", "LeftPaddle1", "both", "off"]:
		Prefs.write(UchiiButton.HANDHELD, use)
		var ready_ := ReadyPart.new(p.desk)
		t.eq(ready_._quick().is_empty(), use == "off", "the last page names the same button: " + use)
		ready_.free()
	b._devices.clear()
	b._names.clear()
	b.how = ""
	UchiiButton.backs = backs
	ButtonPicker.can_listen = listens
	await _end()
	_clean()


func _sent(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	return e


## Some controllers send their button as a key too.
func two_at_once() -> void:
	Prefs.write("setup/step", "hello")
	_start()
	button(JOY_BUTTON_A)
	key(KEY_ENTER)
	for i in 4:
		await t.process_frame
	t.eq(_at(), "games", "one press that comes twice is one step")
	await wait(SetupWalk.DEAF / 1000.0 + 0.05)
	var part := _walk().part
	part.done.emit()
	part.done.emit()
	for i in 4:
		await t.process_frame
	t.eq(_at(), "emulators", "a part is done once")
	if is_instance_valid(part):
		part.done.emit()
	await t.process_frame
	t.eq(_at(), "emulators", "and a page that is gone moves nothing")
	await _end()
	_clean()


## The player leaves while Uchii still looks through the folders they chose.
func first_places() -> void:
	for closed: bool in [false, true]:
		var why := "closed before that" if closed else "left before that"
		Prefs.write("setup/step", "games")
		_start()
		await _settled()
		t.eq(main.games.any(func(g: Game) -> bool: return g.is_system()), true, "a folder brought a system")
		# The look for the folders as they are now takes long.
		main._roms._busy = true
		_walk().desk.use_folder(base + "/drive/roms", false)
		await _press(JOY_BUTTON_START)
		t.eq([main._layers.size(), Prefs.read("home/places")], [0, null], why + ": the player is at home at once, without places")
		if closed:
			main.free()
			await t.process_frame
			_start()
		else:
			# One look that is the last, and brings the folder out.
			main._roms._busy = false
			main._roms._again = false
			main._roms.look()
			t.eq(Prefs.read("home/places"), null, "still none while it looks")
		for i in 900:
			await t.process_frame
			if Prefs.read("home/places") != null:
				break
		var first: Variant = Prefs.read("home/places")
		await _settled()
		t.eq(Prefs.read("home/places") == first, true, why + ": they are written once")
		_no_gaps(why)
		t.eq(main.games.any(func(g: Game) -> bool: return g.is_system()), false, why + ": the folder is out")
		await _end()
		_clean()


## A full drive, or a file that is held.
func could_not_write() -> void:
	OS.set_environment("UCHII_SETUP", "off")
	Accounts.write("steamgriddb", {"key": "made up"})
	_start()
	await _settled()
	Prefs.write("theme_pocket/accent", "orange")
	main._setup.again()
	main._setup._ask_fresh()
	var ask := main._layers[-1] as SetupFresh
	var was := _kept()
	ask.be_on("goes", "accounts")
	await _press(JOY_BUTTON_A)
	ask.be_on("buttons", "fresh")
	SafeFile.stand_in = func(_from: String, _to: String) -> Error: return FAILED
	await _press(JOY_BUTTON_A)
	SafeFile.stand_in = Callable()
	var words := ask.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	t.eq([main._layers[-1] == ask, _differs(was), Accounts.has("steamgriddb"), main._setup.is_first, SetupWords.FRESH_FAILED in words], [true, {}, true, false, true], "it did not work: the page stays and says so, and nothing is lost")
	await _press(JOY_BUTTON_A)
	t.eq([_at(), Accounts.has("steamgriddb"), Prefs.read("theme_pocket/accent")], ["hello", false, Prefs.DEFAULTS["theme_pocket/accent"]], "and the next try works")
	await _end()
	_clean()
	Prefs.remove("theme_pocket/accent")
	OS.set_environment("UCHII_SETUP", "on")


func _links() -> int:
	return main.find_children("*", "AccountsDesk", true, false).size()


## The page for the phone is open once, and never behind another page.
func one_link() -> void:
	OS.set_environment("UCHII_SETUP", "off")
	_start()
	await _settled()
	main._setup.again()
	var page := main._layers[-1] as SetupAgain
	page.be_on("list", "accounts")
	await _press(JOY_BUTTON_A)
	t.eq([page.part.id, page.part.is_open, _links()], ["accounts", true, 1], "it runs while the player is there")
	var over := SetupFresh.new()
	main._open(over)
	await t.process_frame
	t.eq(_links(), 0, "not while something else is in front")
	main._drop(over)
	await t.process_frame
	t.eq(_links(), 1, "and again after that")
	# As a finger does it, without going back to the list first.
	for p: SetupPlace in page._places:
		if p.id == "all":
			page._did(p, 1)
			break
	await t.process_frame
	t.eq([_at(), _links()], ["hello", 0], "and ends when another page covers it")
	await wait(SetupWalk.DEAF / 1000.0 + 0.05)
	_walk()._to("accounts")
	await t.process_frame
	t.eq(_links(), 1, "one at a time")
	await _press(JOY_BUTTON_START)
	t.eq([main._layers[-1], _links()], [page, 1 if page.part.is_open else 0], "leaving closes it")
	await _end()
	_clean()
	OS.set_environment("UCHII_SETUP", "on")


## Only a key that came or went is news for the rest of Uchii.
func keys_told() -> void:
	var l := RommLibrary.new()
	var how := ["ok"]
	var check := func(done: Callable) -> void: done.call(how[0])
	Accounts.write("retro", {"user": "made", "key": "up"})
	var d := AccountsDesk.new({"retro": check, "steamgriddb": check, "romm": check}, l)
	var news := []
	var asked := []
	d.account_changed.connect(func(s: String) -> void: news.append(s))
	d.checked.connect(func(s: String, h: String) -> void: asked.append([s, h]))
	d.attempt("retro")
	t.eq([news, asked], [[], [["retro", "ok"]]], "a key that was there and is good changes nothing")
	how[0] = "offline"
	d.link.got.emit("retro", {"user": "made", "key": "new"})
	t.eq(news, [], "a new one that could not be asked about yet")
	SafeFile.stand_in = func(_from: String, _to: String) -> Error: return FAILED
	d.link.got.emit("retro", {"user": "made", "key": "newer"})
	SafeFile.stand_in = Callable()
	t.eq([news, d.short("retro"), Accounts.read("retro", "key")], [[], "Could not be saved", "new"], "one that could not be kept is said so, and is not used")
	how[0] = "ok"
	d.attempt("retro")
	d.attempt("retro")
	t.eq(news, ["retro"], "is told once it is good")
	d.press("retro", "options")
	t.eq([news, Accounts.has("retro")], [["retro", "retro"], false], "and one that was removed")
	d.free()
	l.free()


## The last page says what really came of the emulators.
func outcomes() -> void:
	var d := SetupDesk.new()
	d.roms = RomLibrary.new()
	d.installer = FlatpakInstall.new()
	d.queue = InstallQueue.new(d.installer)
	d.store_games = func() -> Array[Game]: return [] as Array[Game]
	var page := ReadyPart.new(d)
	t.eq(page._going(), [], "nothing was asked for")
	d.asked = {"ppsspp": true, "pcsx2": true}
	t.eq(page._going(), [], "all were stopped")
	d.installer.done.emit(Emulators.package("ppsspp"), "")
	t.eq(page._going()[0], SetupWords.SOME_INSTALLED % [1, 2], "one got here and one was stopped")
	d.queue.failed = {"pcsx2": "No internet"}
	t.eq(page._going()[2], "bad", "one failed")
	d.queue.found(["ppsspp", "pcsx2"])
	t.eq(page._going()[0], SetupWords.INSTALLED, "both are here, however they came")
	page.free()
	d.queue.free()
	d.installer.free()
	d.roms.free()
