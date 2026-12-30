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
	Prefs.remove(KeptState.PREF)
	whole()
	settings_of_retroarch()
	_forget()
	taking_in()
	_forget()
	starting()
	_forget()
	unseen_saves()
	_forget()
	left_behind()
	_forget()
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
	t.eq(AutoState.change(config, base, false), {}, "off changes nothing")
	t.eq(AutoState.went_on_by_itself(config, base), true, "RetroArch went on by itself before")
	t.eq(AutoState.change(config, base, true), {"savestate_auto_save": "true", "savestate_auto_load": "false"}, "it saves at its end and loads nothing by itself")
	# It keeps what it was started with.
	t.put(config, "savestate_auto_load = \"false\"\nsavestate_auto_save = \"true\"\n")
	AutoState.change(config, base, true)
	t.eq(AutoState.went_on_by_itself(config, base), false, "that is asked only once")
	t.eq(AutoState.change(config, base, false), {"savestate_auto_save": "false", "savestate_auto_load": "true"}, "turned off, the player's own comes back")
	t.eq(AutoState.change(config, base, false).size(), 2, "until RetroArch has taken it")
	t.put(config, "savestate_auto_load = \"true\"\nsavestate_auto_save = \"false\"\n")
	t.eq([AutoState.change(config, base, false), FileAccess.file_exists(base + "/before_closing.cfg")], [{}, false], "and then all is as it was")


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


func failing() -> void:
	t.eq([_ends_with(""), _ends_with("")], ["cannot", ""], "a core without states is told once")
	t.eq(KeptState.promise(WITH, g), "no", "and nothing is promised")
	t.eq([_ends_with("now"), KeptState.promise(WITH, g)], ["kept", "yes"], "until it can")
	KeptState.begin(WITH, g, true)
	t.eq([KeptState.finish(WITH, g, _now() - 60, true, false).how, KeptState.promise(WITH, g)], ["", "yes"], "a crash says nothing about the core")
	t.put(KeptState.NOTES, "[broken")
	t.eq([KeptState.promise(WITH, g), KeptState.made_at(WITH, g), KeptState.all_left_open()], ["maybe", 0, []], "a broken note does no harm")


func what_is_said() -> void:
	t.eq([KeptState.is_on(WITH), KeptState.is_on("dolphin"), KeptState.is_on("ppsspp"), KeptState.promise("dolphin", g)], [true, false, false, "no"], "on at first, in RetroArch only")
	Prefs.write(KeptState.PREF, false)
	t.eq(KeptState.is_on(WITH), false, "the player can turn it off")
	Prefs.remove(KeptState.PREF)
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
	for closing: String in ["yes", "maybe", "no"]:
		var one: QuickPanel = open.call(0, closing)
		words.append(one._closing())
		one.move(Vector2i.LEFT)
		t.eq(one.slot, 0, "without such a state there is no place for it")
		one.free()
	# Every row there can be, on the lowest screen: the hints are right below.
	system.can_sleep = true
	system.volume = 0.5
	system.brightness = 0.5
	var all := {"rows": ["slot", "save", "load", "fast", "restart", "menu"], "fast": false, "menu": "RetroArch", "slot": 0, "slots": [0, 9], "saved": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "closed": _now(), "closing": "yes", "hint": "Hold Right Legion button and press RT to fast forward"}
	var full := QuickPanel.new(system, [80, false], false, true, null, all)
	full.size = Vector2(1280, 800)
	full.refresh()
	var card: Control = full._rows[0].get_parent().get_parent()
	t.eq([full._ids.size(), card.get_combined_minimum_size().y <= full.size.y + card.offset_bottom - card.offset_top], [10, true], "all rows fit above the hints")
	full.free()
	t.eq(words, ["Sure? It saves your place first", "Sure? It saves first, if it can", "Sure? Unsaved progress is lost"], "the question tells the truth")
	system.free()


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
		p._since = Time.get_ticks_msec() - 60000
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
	await _left_before_fetched(p, fresh)
	p.library.free()
	p.free()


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
