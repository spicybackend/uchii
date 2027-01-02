extends RefCounted
## Checks for saving a game as it closes: that a state is whole before it takes
## its place, that none of the player's own is touched, and which one a game
## starts with. The states here are made up.

const WITH := "ra:gambatte"

var t: SceneTree
var base := OS.get_user_data_dir() + "/test-closing"
var g := Game.new()


func _init(runner: SceneTree) -> void:
	t = runner


func run() -> void:
	t.wipe(base)
	g.store = "rom"
	g.system = "gb"
	g.path = "/roms/gb/Made-up game (World).gb"
	Prefs.write("emulators/settings", {"retroarch": "ours", "dolphin": "ours", "pcsx2": "own"})
	# From 0.4.0, which had a setting for this.
	Prefs._file.set_value("roms", "keep", false)
	whole()
	settings_of_retroarch()
	_forget()
	taking_in()
	_forget()
	starting()
	_forget()
	unseen_saves()
	_forget()
	held()
	_forget()
	clock_ahead()
	_forget()
	left_behind()
	_forget()
	dropping()
	_forget()
	await waiting()
	failing()
	_forget()
	what_is_said()
	_forget()
	panel()
	_forget()
	saves()
	news()
	await player()
	_forget()
	Prefs.write("emulators/settings", {})
	t.wipe(base)


func _forget() -> void:
	t.wipe(ProjectSettings.globalize_path("user://saves/gb"))
	t.wipe(ProjectSettings.globalize_path("user://saves/n3ds"))
	t.wipe(ProjectSettings.globalize_path("user://saves/gc"))
	for f: String in [KeptState.NOTES, RomResume.NOTES]:
		DirAccess.remove_absolute(f)
	Prefs.write(RomResume.PREF, false)
	g.system = "gb"


## As RetroArch writes one that is not packed. `text` tells them apart.
static func plain(text: String) -> PackedByteArray:
	var b := "RASTATE".to_ascii_buffer() + PackedByteArray([1])
	var body := text.to_ascii_buffer()
	b += "MEM ".to_ascii_buffer() + _u32(body.size()) + body
	while b.size() % 8 != 0:
		b.append(0)
	return b + "END ".to_ascii_buffer() + _u32(0)


static func _u32(n: int) -> PackedByteArray:
	return PackedInt32Array([n]).to_byte_array()


static func packed(pieces: Array, all: int) -> PackedByteArray:
	var b := "#RZIPv".to_ascii_buffer() + PackedByteArray([1, 35]) + _u32(100) + PackedInt64Array([all]).to_byte_array()
	for p: int in pieces:
		b += _u32(p)
		for i in p:
			b.append(7)
	return b


func _put(path: String, bytes: PackedByteArray) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


func _text(path: String) -> String:
	return FileAccess.get_file_as_bytes(path).slice(16).get_string_from_ascii().trim_suffix("END ") if FileAccess.file_exists(path) else ""


func _now() -> int:
	return int(Time.get_unix_time_from_system())


## The game ran for a minute and RetroArch ended well.
func _ends_with(text: String, seconds := 60) -> String:
	KeptState.begin(WITH, g, true)
	if text != "":
		_put(KeptState.fresh(g), plain(text))
	return KeptState.finish(WITH, g, _now() - seconds, true, true).how


func _age(path: String, seconds: int) -> void:
	t.touch(path, _now() - seconds)


func whole() -> void:
	var is_whole := func(b: PackedByteArray) -> bool:
		_put(base + "/s", b)
		return StateFile.is_whole(base + "/s")
	var p := packed([40, 60, 9], 210)
	t.eq([is_whole.call(p), is_whole.call(p.slice(0, -1)), is_whole.call(p.slice(0, 80)), is_whole.call(packed([40, 60], 210)), is_whole.call(packed([40, 60, 9], 0))], [true, false, false, false, false], "a packed state is whole only with all its pieces and its size")
	var u := plain("0123456789")
	t.eq([is_whole.call(u), is_whole.call(u.slice(0, -8)), is_whole.call(u.slice(0, 20))], [true, false, false], "one that is not packed has an end")
	t.eq([is_whole.call(PackedByteArray()), StateFile.is_whole(base + "/none"), is_whole.call("old kind".to_ascii_buffer())], [false, false, true], "empty, missing, and the kind that says nothing")


func settings_of_retroarch() -> void:
	var config := base + "/ra.cfg"
	t.put(config, "savestate_auto_load = \"true\"\nother = \"1\"\n")
	t.eq(AutoState.goes_on_by_itself(config), true, "RetroArch went on by itself before")
	t.put(config, "savestate_auto_load = \"false\"\nsavestate_auto_save = \"true\"\n")
	t.eq([AutoState.goes_on_by_itself(config), AutoState.goes_on_by_itself(base + "/none")], [false, false], "ours does not")
	t.eq(AutoState.OURS, {"savestate_auto_save": "true", "savestate_auto_load": "false"}, "it saves at its end and loads nothing by itself")


func taking_in() -> void:
	var slot := InGame.state_file("retroarch", g, 0)
	_put(slot, plain("slot 0"))
	_put(slot + "4", plain("slot 4"))
	t.eq(_ends_with("one"), "kept", "a state from the end is taken in")
	t.eq([_text(KeptState.file(g)), FileAccess.file_exists(KeptState.fresh(g))], ["one", false], "in a place of its own")
	_put(KeptState.fresh(g) + ".png", PackedByteArray([1]))
	t.eq([_ends_with("two"), _text(KeptState.file(g)), _text(KeptState.older(g)), FileAccess.file_exists(KeptState.file(g) + ".png")], ["kept", "two", "one", true], "the last one stays as a second copy, and a picture comes along")
	t.eq([_ends_with("three"), _text(KeptState.older(g)), FileAccess.file_exists(KeptState.file(g) + ".png"), FileAccess.file_exists(KeptState.older(g) + ".png")], ["kept", "two", false, true], "each with its own picture")
	t.eq([_ends_with("title screen", 3), _text(KeptState.file(g)), FileAccess.file_exists(KeptState.fresh(g))], ["", "three", false], "a few seconds are not worth more than the last game")
	KeptState.begin(WITH, g, true)
	_put(KeptState.fresh(g), plain("half of it").slice(0, 20))
	t.eq([KeptState.finish(WITH, g, _now() - 60, true, true).how, _text(KeptState.file(g)), _text(KeptState.older(g))], ["broken", "three", "two"], "half a state replaces nothing")
	KeptState.begin(WITH, g, false)
	_put(KeptState.fresh(g), plain("RetroArch's own"))
	t.eq([KeptState.finish(WITH, g, _now() - 60, false, true).how, _text(KeptState.fresh(g))], ["", "RetroArch's own"], "turned off, a state of RetroArch's own stays where it is")
	t.eq([_text(slot), _text(slot + "4")], ["slot 0", "slot 4"], "no slot was touched")
	var files := KeptState.finish("dolphin", g, _now(), false, true)
	t.eq([files.how, files.state], ["", ""], "nothing for other emulators")
	# The clock was 13 hours ahead when the game started.
	t.eq([_ends_late("two hours later", 7200), _text(KeptState.file(g))], ["kept", "two hours later"], "a clock that was set back does not make a long game a short one")
	t.eq([_ends_late("title again", 3), _text(KeptState.file(g))], ["", "two hours later"], "nor a short one a long one")
	KeptState.begin(WITH, g, true)
	KeptState._began.clear()
	_put(KeptState.fresh(g), plain("nobody was there"))
	t.eq([KeptState.finish(WITH, g, _now() + 11 * 3600, true, false).how, _text(KeptState.file(g))], ["kept", "nobody was there"], "if Uchii was gone meanwhile it is kept too")


func _ends_late(text: String, seconds: int) -> String:
	KeptState.begin(WITH, g, true)
	KeptState._began[g.key()] = Time.get_ticks_msec() - seconds * 1000
	_put(KeptState.fresh(g), plain(text))
	return KeptState.finish(WITH, g, _now() + 13 * 3600 - seconds, true, true).how


func starting() -> void:
	var save := RomResume.folder(g) + "/Made-up game (World).srm"
	t.put(save, "level 1")
	_ends_with("one")
	t.eq(KeptStart.to_start(WITH, g), "", "not unless the player wants it")
	Prefs.write(RomResume.PREF, true)
	t.eq(KeptStart.to_start(WITH, g), KeptState.file(g), "the state from when it closed")
	t.put(save, "level 1")
	t.eq(KeptStart.to_start(WITH, g), KeptState.file(g), "the same save, written again")
	t.eq([KeptStart.to_start("ra:sameboy", g), KeptStart.to_start("dolphin", g)], ["", ""], "not in another core or emulator")
	t.put(save, "level 2")
	t.eq(KeptStart.to_start(WITH, g), "", "not when the game has saved since")
	t.eq(KeptState.made_at(WITH, g) > 0, true, "but the player can still load it")
	t.put(save, "level 1")
	var slot := InGame.state_file("retroarch", g, 0) + "2"
	_put(slot, plain("newer"))
	t.touch(slot, _now() + 60)
	t.eq(KeptStart.to_start(WITH, g), "", "not when a slot is newer")
	_age(slot, 600)
	t.eq(KeptStart.to_start(WITH, g), KeptState.file(g), "an older slot does not matter")
	_put(KeptState.file(g), plain("changed by someone"))
	_age(KeptState.file(g), 5)
	t.eq(KeptStart.to_start(WITH, g), "", "not one that is not ours")

	# The link RetroArch follows.
	_ends_with("two")
	var first := InGame.state_file("retroarch", g, 0)
	t.eq([KeptStart.lead(g, 2, KeptState.file(g)), _text(first + "2.entry"), _text(slot)], [true, "two", "newer"], "it is beside the slot, not in it")
	t.eq([KeptStart.is_lead(first + "2.entry"), KeptStart.is_lead(slot), InGame._states(g).any(func(f: String) -> bool: return f.ends_with(".entry"))], [true, false, false], "saving in a slot does not see it")
	t.eq(KeptStart.lead(g, 2, KeptState.file(g)), false, "nothing is replaced by it")
	if WindowsEmulators.is_here():
		FileAccess.set_read_only_attribute(first + "2.entry", true)
		KeptStart.clear(g)
		t.eq([FileAccess.file_exists(first + "2.entry"), KeptStart.is_lead(first + "2.entry")], [true, true], "one that cannot go yet is still known as ours")
		FileAccess.set_read_only_attribute(first + "2.entry", false)
	KeptState.begin(WITH, g, true)
	t.eq([FileAccess.file_exists(first + "2.entry"), _text(KeptState.file(g))], [false, "two"], "it goes, what it leads to stays")
	g.system = "dreamcast"
	t.eq(KeptStart.to_start("ra:flycast", g), "", "not where games share a save")
	g.system = "gb"

	# A save that was changed after RetroArch had ended.
	KeptState.begin(WITH, g, true)
	_put(KeptState.fresh(g), plain("three"))
	_age(KeptState.fresh(g), 300)
	t.put(save, "from another device")
	t.eq([KeptState.finish(WITH, g, _now() - 900, true, false).how, KeptStart.to_start(WITH, g)], ["kept", ""], "a save from another time makes it doubtful")


## A virus scanner reads the new state and lets nobody rename it. `times`: so
## often the name `to` is refused.
static func refuse(to: String, times: int) -> void:
	var left := [times]
	SafeFile.in_two_steps = true
	SafeFile.stand_in = func(from: String, at: String) -> Error:
		if FileAccess.file_exists(at):
			DirAccess.remove_absolute(at)
		if at == to and left[0] > 0:
			left[0] -= 1
			return FAILED
		return DirAccess.rename_absolute(from, at)


func held() -> void:
	var was := SafeFile.in_two_steps
	var tries := SafeFile.TRIES + 1
	Prefs.write(RomResume.PREF, true)
	_ends_with("the day before")
	_ends_with("yesterday")
	refuse(KeptState.file(g), 1)
	t.eq([_ends_with("today"), _text(KeptState.file(g)), _text(KeptState.older(g))], ["kept", "today", "yesterday"], "a state that is held for a moment gets its place after that")
	refuse(KeptState.file(g), tries)
	t.eq([_ends_with("tomorrow"), _text(KeptState.file(g)), KeptStart.to_start(WITH, g) == KeptState.file(g)], ["broken", "today", true], "one that is not free keeps the last place where it was")
	t.eq(_text(KeptState.fresh(g)), "tomorrow", "and is still there itself")
	DirAccess.remove_absolute(KeptState.fresh(g))
	refuse(KeptState.file(g), tries * 2)
	t.eq([_ends_with("tomorrow"), _text(KeptState.older(g)), KeptStart.to_start(WITH, g) == KeptState.older(g)], ["broken", "today", true], "also if the last one cannot go back")
	SafeFile.stand_in = Callable()
	# Starting again with other settings.
	_forget()
	Prefs.write(RomResume.PREF, true)
	var again := func(text: String) -> String:
		KeptState.begin(WITH, g, true)
		KeptState.choose(g, KeptState.AGAIN)
		_put(KeptState.fresh(g), plain(text))
		return KeptState.finish(WITH, g, _now() - 60, true, true).how
	again.call("one")
	refuse(KeptState.again(g), tries)
	t.eq([again.call("two"), _text(KeptStart.to_start(WITH, g))], ["broken", "one"], "the place for starting again is as safe")
	SafeFile.stand_in = Callable()
	t.eq([again.call("three"), _text(KeptStart.to_start(WITH, g)), DirAccess.get_files_at(KeptState.again(g).get_base_dir()).size()], ["kept", "three", 1], "and leaves nothing behind")
	SafeFile.in_two_steps = was


## The clock was 13 hours ahead when the player saved in a slot.
func clock_ahead() -> void:
	Prefs.write(RomResume.PREF, true)
	var slot := InGame.state_file("retroarch", g, 1)
	_put(slot, plain("slot"))
	t.touch(slot, _now() + 13 * 3600)
	t.eq([_ends_with("two hours later"), _text(KeptStart.to_start(WITH, g))], ["kept", "two hours later"], "a slot from before is not newer, whatever its time says")
	var all := KeptState.notes()
	all.games[g.key()].now.erase("slot_at")
	t.put(KeptState.NOTES, JSON.stringify(all))
	t.eq(KeptStart.to_start(WITH, g), "", "a note of 0.8.1 does not know that")
	_ends_with("later still")
	t.touch(slot, _now() + 14 * 3600)
	t.eq(KeptStart.to_start(WITH, g), "", "nor does it count once the slot was saved again")


## The 3DS core has its saves in folders below.
func unseen_saves() -> void:
	const CORE := "ra:azahar"
	g.system = "n3ds"
	Prefs.write(RomResume.PREF, true)
	t.put(RomResume.folder(g) + "/Azahar/save.bin", "x")
	KeptState.begin(CORE, g, true)
	_put(KeptState.fresh(g), plain("one"))
	KeptState.finish(CORE, g, _now() - 60, true, true)
	t.eq(KeptStart.to_start(CORE, g), KeptState.file(g), "right after it closed all is known")
	KeptState.begin(CORE, g, true)
	KeptState.finish(CORE, g, _now() - 60, true, false)
	t.eq(KeptStart.to_start(CORE, g), "", "after a time that was not saved it is not")


## Uchii was ended together with the game, or before it.
func left_behind() -> void:
	KeptState.begin(WITH, g, true)
	KeptState.is_run_by(g, OS.get_process_id())
	t.eq([KeptState.left_open(g).with, KeptState.all_left_open(), KeptState.still_runs(g)], [WITH, [g.key()], false], "a time nobody saw the end of, and another process with its number")
	_put(KeptState.fresh(g), plain("alone"))
	# It started long enough ago.
	var all := KeptState.notes()
	all.games[g.key()].open.since = str(_now() - 100)
	t.put(KeptState.NOTES, JSON.stringify(all))
	var last := KeptState.begin(WITH, g, true)
	t.eq([last.how, last.with, _text(KeptState.file(g))], ["kept", WITH, "alone"], "the next start takes it in")
	KeptState.finish(WITH, g, _now(), true, false)
	t.eq([KeptState.left_open(g), KeptState.begin(WITH, g, true)], [{}, {}], "and there is nothing more to tell")
	KeptState.finish(WITH, g, _now(), true, false)
	_put(KeptState.fresh(g), plain("from RetroArch"))
	KeptState.begin(WITH, g, true)
	t.eq([_text(KeptState.file(g)), _text(KeptState.older(g))], ["from RetroArch", "alone"], "one RetroArch made for the player before is not lost")


## The player closes the game without saving their place.
func dropping() -> void:
	var save := RomResume.folder(g) + "/Made-up game (World).srm"
	Prefs.write(RomResume.PREF, true)
	t.put(save, "level 1")
	_ends_with("one")
	var closes := func(what: String, text: String, ago: int) -> Dictionary:
		KeptState.begin(WITH, g, true)
		KeptState.choose(g, what)
		var all := KeptState.notes()
		all.games[g.key()].open.since = str(_now() - 5000)
		all.games[g.key()].open.chosen = str(_now() - ago)
		t.put(KeptState.NOTES, JSON.stringify(all))
		_put(KeptState.fresh(g), plain(text))
		return KeptState.finish_late(g)
	var files: Dictionary = closes.call(KeptState.DROP, "not wanted", 0)
	t.eq([files.how, files.state, files.dropped, _text(KeptState.file(g)), FileAccess.file_exists(KeptState.fresh(g))], ["", "", true, "one", false], "what RetroArch wrote is thrown away, also when Uchii was ended in between")
	t.eq([KeptStart.to_start(WITH, g), KeptState.promise(WITH, g)], [KeptState.file(g), "yes"], "the place from before is still where it starts")
	t.put(save, "level 2")
	closes.call(KeptState.DROP, "not wanted", 0)
	t.eq([KeptStart.to_start(WITH, g), SaveState.find(WITH, g)], ["", {}], "not if the game has saved since, and RomM gets no state with that save")
	t.eq([closes.call(KeptState.DROP, "much later", 3000).how, _text(KeptState.file(g))], ["kept", "much later"], "a choice that never got to the game does not count for its end hours later")
	KeptState.begin(WITH, g, true)
	KeptState.choose(g, KeptState.DROP)
	KeptState.finish(WITH, g, _now() - 60, true, true)
	t.eq(KeptState.promise(WITH, g), "yes", "without a state nobody is told that the core cannot")
	t.eq([_ends_with("title", 3), _text(KeptState.file(g))], ["", "much later"], "a few seconds are not worth it by themselves")
	KeptState.begin(WITH, g, true)
	KeptState.choose(g, KeptState.SAVE)
	_put(KeptState.fresh(g), plain("asked for"))
	t.eq([KeptState.finish(WITH, g, _now() - 3, true, true).how, _text(KeptState.file(g))], ["kept", "asked for"], "but they are when the player says so")


func failing() -> void:
	t.eq([_ends_with(""), _ends_with("")], ["cannot", ""], "a core without states is told once")
	t.eq(KeptState.promise(WITH, g), "no", "and nothing is promised")
	t.eq([_ends_with("now"), KeptState.promise(WITH, g)], ["kept", "yes"], "until it can")
	KeptState.begin(WITH, g, true)
	t.eq([KeptState.finish(WITH, g, _now() - 60, true, false).how, KeptState.promise(WITH, g)], ["", "yes"], "a crash says nothing about the core")
	t.put(KeptState.NOTES, "[broken")
	t.eq([KeptState.promise(WITH, g), KeptState.made_at(WITH, g), KeptState.all_left_open()], ["maybe", 0, []], "a broken note does no harm")


func what_is_said() -> void:
	t.eq([KeptState.is_possible(WITH), KeptState.is_possible("dolphin"), KeptState.is_possible("ppsspp"), KeptState.is_possible("pcsx2"), KeptState.promise("dolphin", g)], [true, false, false, false, "no"], "where it is possible, whatever 0.4.0 had set, and not with the player's own settings")
	t.eq(Prefs.DEFAULTS.has("roms/keep"), false, "that setting is gone")
	t.eq(KeptState.promise(WITH, g), "maybe", "never tried")
	var config := KeptState._config()
	t.put(config, "cheevos_enable = \"true\"\ncheevos_hardcore_mode_enable = \"true\"\n")
	t.eq(KeptState.promise(WITH, g), "no", "a state cannot be loaded in hardcore, so it is not promised")
	t.put(config, "cheevos_enable = \"true\"\ncheevos_hardcore_mode_enable = \"false\"\n")
	t.eq(KeptState.promise(WITH, g), "maybe", "without hardcore it can")
	DirAccess.remove_absolute(config)


class Untouched extends SystemControl:
	func read() -> void:
		pass


func panel() -> void:
	var system := Untouched.new()
	var got := []
	var open := func(closed: int, closing: String) -> QuickPanel:
		var about := {"rows": ["slot", "save", "load"], "fast": false, "menu": "RetroArch", "slot": 0, "slots": [0, 9], "saved": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "closed": closed, "closing": closing}
		var p := QuickPanel.new(system, [80, false], false, true, null, JSON.parse_string(JSON.stringify(about)))
		p.picked.connect(func(id: String) -> void: got.append([id, p.slot]))
		return p
	var p: QuickPanel = open.call(_now() - 7300, "yes")
	p.move(Vector2i.LEFT)
	t.eq(p.slot, InGame.CLOSED, "before the first slot is the state from when it closed")
	p.move(Vector2i.LEFT)
	t.eq(p.slot, InGame.CLOSED, "and nothing before that")
	p.move(Vector2i.DOWN)
	p.press("accept")
	t.eq(got, [], "the player saves in slots only")
	p.move(Vector2i.DOWN)
	p.press("accept")
	p.press("accept")
	t.eq(got, [["load", InGame.CLOSED]], "it is loaded after asking")
	p.move(Vector2i.UP)
	p.move(Vector2i.UP)
	p.move(Vector2i.RIGHT)
	t.eq(p.slot, 0, "back to the first slot")
	for i in 10:
		p.press("accept")
	t.eq(p.slot, InGame.CLOSED, "A goes round through all of them")
	t.eq(p._game_rows()[2][3], "2 h ago", "when that was")
	p.free()
	var words := []
	var asked := []
	for closing: String in ["yes", "maybe", "no"]:
		var one: QuickPanel = open.call(0, closing)
		words.append(one._closing_rows().map(func(r: Array) -> String: return r[2]))
		got.clear()
		for id: String in ["save_close", "close_game"] if closing != "no" else ["close_game"]:
			one._go(one._ids.find(id))
			one.press("accept")
			asked.append([closing, id, not got.is_empty(), one._closing_rows()[1 if id == "close_game" and closing != "no" else 0][2]])
			# Changing one's mind.
			one.move(Vector2i.UP)
			one.move(Vector2i.DOWN)
			t.eq(one._sure, "", "another row takes the question back")
			got.clear()
		one.move(Vector2i.LEFT)
		t.eq(one.slot, 0, "without such a state there is no place for it")
		one.free()
	# Every row there can be, on the lowest screen: the hints are right below.
	system.can_sleep = true
	system.volume = 0.5
	system.brightness = 0.5
	var all := {"rows": ["slot", "save", "load", "fast", "restart", "menu"], "fast": false, "menu": "RetroArch", "slot": 0, "slots": [0, 9], "saved": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "closed": _now(), "closing": "maybe", "hint": "Hold Right Legion button and press RT to fast forward"}
	var full := QuickPanel.new(system, [80, false], false, true, null, all)
	full.size = Vector2(1280, 800)
	full.refresh()
	var card: Control = full._rows[0].get_parent().get_parent()
	# On 1280 by 720 there are 800 of our points too.
	t.eq([full._ids.size(), card.get_combined_minimum_size().y <= full.size.y + card.offset_bottom - card.offset_top], [11, true], "all rows fit above the hints")
	full.free()
	t.eq(words, [["Save and close", "Close without saving"], ["Save and close", "Close without saving"], ["Close game"]], "two ways where the place can be saved")
	t.eq(asked, [["yes", "save_close", true, "Save and close"], ["yes", "close_game", false, "Sure? Unsaved progress is lost"], ["maybe", "save_close", false, "Sure? It saves first, if it can"], ["maybe", "close_game", false, "Sure? Unsaved progress is lost"], ["no", "close_game", false, "Sure? Unsaved progress is lost"]], "it asks only where something can be lost")
	asked_in_menus()
	system.free()


## Closing waits until the slots are back that loading borrowed.
func waiting() -> void:
	var p := RomPlayer.new()
	p.game = g
	p._busy = true
	var pid := OS.create_process("powershell", ["-NoProfile", "-Command", "Start-Sleep 20"]) if WindowsEmulators.is_here() else OS.create_process("sleep", ["20"])
	var id := WorkerThreadPool.add_task(RomPlayer._end.bind(p.get_instance_id(), pid, Callable()))
	await t.create_timer(0.8).timeout
	t.eq(OS.is_process_running(pid), true, "it is not closed while it loads")
	p._busy = false
	while not WorkerThreadPool.is_task_completed(id):
		await t.create_timer(0.1).timeout
	WorkerThreadPool.wait_for_task_completion(id)
	t.eq(OS.is_process_running(pid), false, "but right after")
	await t.process_frame
	p.free()


## The same in Uchii's own menus.
func asked_in_menus() -> void:
	var p := RomPlayer.new()
	p.game = g
	p._choice = WITH
	p._keeps = true
	var c := ClosingRows.new(p)
	t.eq(c.rows("x"), [], "nothing runs")
	# This process stands for the game. It is never ended here.
	p._pid = OS.get_process_id()
	p._stopping = true
	KeptState.begin(WITH, g, true)
	t.eq([c.rows("x").map(func(r: Array) -> String: return r[2]), c.pick("save_game"), c.rows("x")[0][2]], [["Save and close", "Close without saving"], false, "Sure? It saves first, if it can"], "never tried, so it asks")
	t.eq(c.rows("x").map(func(r: Array) -> String: return r[4].below), ["x", "x"], "both say what comes after")
	t.eq([c.leave(), c.leave(), c.rows("x")[0][2]], [true, false, "Save and close"], "going on takes the question back")
	t.eq([c.pick("drop_game"), c.rows("x")[1][2], c.pick("settings"), c.pick("drop_game"), c.pick("drop_game")], [false, "Sure? Unsaved progress is lost", false, false, true], "and only twice the same row closes")
	KeptState.finish(WITH, g, _now(), false, true)
	_ends_with("one")
	t.eq(c.pick("save_game"), true, "saving asks nothing once it is known to work")
	p.free()


func saves() -> void:
	var dir := RomResume.folder(g)
	for f: String in ["Made-up game (World).srm", "Made-up game (World).rtc", "Made-up game (World) 2.srm"]:
		t.put(dir + "/" + f, "x")
	t.eq(Array(GameSaves.of(WITH, g, 0)).map(func(f: String) -> String: return f.get_file().get_extension()), ["rtc", "srm"], "the saves named after the game")
	g.system = "gc"
	var gc := ProjectSettings.globalize_path("user://saves/gc")
	for f: String in ["memory-cards/EUR/Card A/new.gci", "memory-cards/EUR/Card A/old.gci", "states/x.s01"]:
		t.put(gc + "/" + f, "x")
	_age(gc + "/memory-cards/EUR/Card A/old.gci", 900)
	t.eq(Array(GameSaves.of("dolphin", g, _now() - 60)).map(func(f: String) -> String: return f.get_file()), ["new.gci"], "for others what changed meanwhile, without states")
	t.eq(GameSaves.of("pcsx2", g, 0).size(), 0, "nothing with the player's own settings")
	g.system = "gb"


func news() -> void:
	g.title = "Made-up game"
	var hows := ["kept", "cannot", "full", "broken", "hung"].map(func(how: String) -> Array:
		var p := ClosingNews.about(g, WITH, how)
		return [p.how, p.is_mild, p.detail.contains("Made-up game")])
	t.eq(hows, [["good", false, true], ["bad", true, true], ["bad", false, true], ["bad", false, true], ["bad", false, true]], "what the player hears names the game")
	t.eq(ClosingNews.about(g, WITH, ""), null, "or nothing")


## A stand-in for RetroArch that ends in several ways.
func player() -> void:
	var here := WindowsEmulators.is_here()
	var p := RomPlayer.new()
	p.library = RomLibrary.new()
	t.root.add_child(p)
	var said := []
	p.closing.connect(func(_g: Game) -> void: said.append("closing"))
	p.kept.connect(func(_g: Game, choice: String, files: Dictionary) -> void: said.append([choice, files.how, p.is_running()]))
	p.ended.connect(func() -> void: said.append("ended"))
	p.failed.connect(func(_text: String) -> void: said.append("failed"))
	var play := func(script: String, keeps: bool) -> void:
		said.clear()
		p.game = g
		p._choice = WITH
		p._keeps = keeps
		p._stopping = false
		p._how = ""
		p._played.start()
		p._played._sum = 60000
		p._started = _now() - 60
		KeptState.begin(WITH, g, keeps)
		# Not sh: that counts as something around an emulator.
		p._pid = OS.create_process("powershell", ["-NoProfile", "-Command", script]) if here else OS.create_process("bash", ["-c", script])
		p._watch.start()
	var until_over := func() -> void:
		for i in 600:
			if not p.is_running():
				return
			await t.create_timer(0.02).timeout
	_put(base + "/made", plain("made"))
	var fresh := KeptState.fresh(g)
	DirAccess.make_dir_recursive_absolute(fresh.get_base_dir())
	# A script cannot hear on Windows that it is asked to end.
	if not here:
		play.call("trap 'cp \"%s/made\" \"%s\"; exit 0' TERM; while :; do sleep 0.05; done" % [base, ButtonMap.for_shell(fresh)], true)
		await t.create_timer(0.3).timeout
		p.quit_game()
		p.quit_game()
		await until_over.call()
		t.eq([said, _text(KeptState.file(g))], [["closing", [WITH, "kept", false], "ended"], "made"], "closing twice saves once, and it is told before the end is")
	play.call("Copy-Item -LiteralPath '%s/made' -Destination '%s'" % [base.replace("'", "''"), fresh.replace("'", "''")] if here else "cp \"%s/made\" \"%s\"" % [base, ButtonMap.for_shell(fresh)], true)
	await until_over.call()
	t.eq(said, [[WITH, "kept", false], "ended"], "the player left inside the emulator")
	play.call("exit 3", true)
	await until_over.call()
	t.eq(said, [[WITH, "", false], "ended"], "a crash is an end too")
	play.call("Start-Sleep 60" if here else "trap '' TERM; while :; do sleep 0.05; done", true)
	await t.create_timer(0.3).timeout
	var pid := p._pid
	var start := Time.get_ticks_msec()
	t.eq(EmulatorRun.end(pid, 0.5, func() -> bool: return Time.get_ticks_msec() - start < 1200), "stopped", "one that hangs is ended")
	t.eq(Time.get_ticks_msec() - start > 1200, true, "but not while it still writes")
	p._stopping = true
	p._how = "stopped"
	await until_over.call()
	t.eq(said[0], [WITH, "hung", false], "and the player hears it")
	play.call("exit 0", false)
	await until_over.call()
	t.eq([said, p.promise()], [[[WITH, "", false], "ended"], "no"], "turned off")
	# Asleep for eight hours after ten minutes, as Windows counts it.
	play.call("exit 0", false)
	var at := [0]
	p.library.plays = RomPlays.new(base + "/plays.json")
	p._played.clock = func() -> int: return at[0]
	p._played.counts_sleep = true
	p._played.start()
	for i in 1200:
		at[0] += 500
		p._played.look()
	at[0] += 8 * 3600 * 1000
	await until_over.call()
	t.eq(g.minutes, 10, "sleep is not play time in an emulated game")
	p._played = PlayClock.new()
	await _left_before_fetched(p, fresh)
	_held_settings(p)
	p.library.free()
	p.free()


## What tells RetroArch the folders of this game cannot be written.
func _held_settings(p: RomPlayer) -> void:
	if WindowsEmulators.is_here():
		return
	var was: Dictionary = Prefs.read("emulators/settings")
	Prefs.write("emulators/settings", {"retroarch": "ours"})
	var dir := ProjectSettings.globalize_path("user://emulators/retroarch")
	p.library.installed = {"retroarch": {"kind": "native", "at": "/bin/true"}}
	p.game = g
	p._choice = WITH
	p._stopping = false
	p._launch()
	var first := p.is_running()
	p._watch.stop()
	p._pid = 0
	p._forget_display()
	p._forget_pause()
	var why := []
	p.failed.connect(func(text: String) -> void: why.append(text))
	FileAccess.set_unix_permissions(dir, 0b101101101)
	p._launch()
	FileAccess.set_unix_permissions(dir, 0b111101101)
	t.eq([first, p.is_running(), why], [true, false, [RetroArchSetup.STUCK]], "without its settings a game does not start with the folders of the last one")
	t.eq(KeptState.left_open(g), {}, "and nothing says that it ran, or its last place would seem too old")
	p._watch.stop()
	p._pid = 0
	p._forget_display()
	p._forget_pause()
	_forget()
	Prefs.write("emulators/settings", was)


## RetroArch left a state that Uchii has not seen yet, and a server has a newer
## one.
func _left_before_fetched(p: RomPlayer, fresh: String) -> void:
	_forget()
	_put(fresh, plain("left here"))
	var seen := []
	p.game = g
	p._choice = WITH
	p.before = func(of: Game, choice: String) -> bool:
		seen.append(_text(KeptState.file(of)) if FileAccess.file_exists(KeptState.file(of)) else "")
		KeptState.step_back(of)
		_put(KeptState.file(of), plain("from the server"))
		KeptState.took(choice, of)
		return false
	await p._draw_border()
	t.eq(seen, ["left here"], "what was left here is known before a server is asked")
	KeptState.begin(WITH, g, true)
	t.eq([_text(KeptState.file(g)), _text(KeptState.older(g))], ["from the server", "left here"], "and does not push the newer one aside")
	KeptState.finish(WITH, g, _now(), true, false)
