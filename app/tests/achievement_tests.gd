extends RefCounted
## Checks for achievements in emulators: the pop-ups, whether one is signed in,
## and what is told after a game. Names, tokens and answers are made up.

var t: SceneTree
var base := ProjectSettings.globalize_path("user://test-achievements")


func _init(runner: SceneTree) -> void:
	t = runner


func run() -> void:
	t.wipe(base)
	_clean()
	untouched()
	there_and_back()
	places()
	now_()
	signed_in()
	pages()
	await group()
	unlocked()
	await after_a_game()
	_clean()
	t.wipe(base)


func _clean() -> void:
	for part: String in AchievementSettings.PARTS:
		Prefs.remove(part)


func _write(id: String, text: String) -> String:
	EmulatorFiles.write(base + "/" + id + AchievementPopups.FILES[id], text)
	return base + "/" + id


func _read(id: String, key: String) -> Variant:
	return EmulatorFiles.read(base + "/" + id + AchievementPopups.FILES[id], AchievementPopups.section(id), key)


func untouched() -> void:
	for id: String in AchievementPopups.KEYS:
		var dir := _write(id, "[Other]\na = 1\n")
		AchievementPopups.set_up(id, dir)
		t.eq([FileAccess.get_file_as_string(dir + AchievementPopups.FILES[id]), FileAccess.file_exists(dir + AchievementPopups.NOTE)], ["[Other]\na = 1\n", false], id + ": nothing is written before the player chose")
		t.wipe(dir)
		AchievementPopups.set_up(id, dir)
		t.eq(FileAccess.file_exists(dir + AchievementPopups.FILES[id]), false, id + ": nor is a file made")


func there_and_back() -> void:
	var dir := _write("retroarch", "cheevos_visibility_unlock = \"true\"\ncheevos_visibility_mastery = \"false\"\ncheevos_token = \"made-up\"\n")
	Prefs.write(AchievementPopups.UNLOCKED, AchievementPopups.HIDE)
	AchievementPopups.set_up("retroarch", dir)
	t.eq([_read("retroarch", "cheevos_visibility_unlock"), _read("retroarch", "cheevos_visibility_mastery"), _read("retroarch", "cheevos_unlock_sound_enable")], ["\"false\"", "\"false\"", null], "hidden, and nothing else is touched")
	t.eq(AchievementPopups.now("retroarch", dir, AchievementPopups.UNLOCKED), "partly", "what it does by itself is not what Uchii wrote")
	# RetroArch writes all of it again when it ends.
	AchievementPopups.set_up("retroarch", dir)
	Prefs.write(AchievementPopups.UNLOCKED, AchievementPopups.SHOW)
	AchievementPopups.set_up("retroarch", dir)
	t.eq([_read("retroarch", "cheevos_visibility_unlock"), _read("retroarch", "cheevos_visibility_mastery")], ["\"true\"", "\"true\""], "shown")
	Prefs.remove(AchievementPopups.UNLOCKED)
	AchievementPopups.set_up("retroarch", dir)
	t.eq([_read("retroarch", "cheevos_visibility_unlock"), _read("retroarch", "cheevos_visibility_mastery"), FileAccess.file_exists(dir + AchievementPopups.NOTE)], ["\"true\"", "\"false\"", false], "taken back, each is as it was before the first choice")
	Prefs.write(AchievementPopups.UNLOCKED, AchievementPopups.HIDE)
	AchievementPopups.set_up("retroarch", dir)
	EmulatorFiles.ini(dir + AchievementPopups.FILES.retroarch, {}, {"": {"cheevos_visibility_unlock": "\"true\""}})
	Prefs.remove(AchievementPopups.UNLOCKED)
	AchievementPopups.set_up("retroarch", dir)
	t.eq(_read("retroarch", "cheevos_visibility_unlock"), "\"true\"", "what the player changed in the emulator meanwhile stays")
	t.eq(FileAccess.get_file_as_string(dir + AchievementPopups.FILES.retroarch).contains("made-up"), true, "the token is left alone")
	dir = _write("dolphin", "[Achievements]\r\nEnabled = True\r\n")
	Prefs.write(AchievementPopups.PROGRESS, AchievementPopups.HIDE)
	Prefs.write(AchievementPopups.UNLOCKED, AchievementPopups.HIDE)
	AchievementPopups.set_up("dolphin", dir)
	t.eq([_read("dolphin", "ChallengeIndicatorsEnabled"), _read("dolphin", "ProgressEnabled"), _read("dolphin", "Enabled")], ["False", "False", "True"], "Dolphin's own way to write it, after Windows' ends of lines too")
	_clean()
	AchievementPopups.set_up("dolphin", dir)
	t.eq([_read("dolphin", "ChallengeIndicatorsEnabled"), _read("dolphin", "Enabled")], [null, "True"], "lines that were not there go again")
	Prefs.write(AchievementPopups.BOARDS, AchievementPopups.HIDE)
	dir = _write("pcsx2", "[Achievements]\nNotifications = true\n")
	AchievementPopups.set_up("pcsx2", dir)
	t.eq([_read("pcsx2", "Notifications"), _read("pcsx2", "LeaderboardNotifications"), _read("pcsx2", "LBOverlays"), _read("pcsx2", "Overlays")], ["true", "false", "false", null], "each part by itself")
	_clean()


## PPSSPP has a place on the screen for each, and none.
func places() -> void:
	var dir := _write("ppsspp", "[Achievements]\nAchievementsUnlockedPos = 2\nAchievementsProgressPos = -1\n")
	Prefs.write(AchievementPopups.UNLOCKED, AchievementPopups.SHOW)
	Prefs.write(AchievementPopups.PROGRESS, AchievementPopups.SHOW)
	AchievementPopups.set_up("ppsspp", dir)
	t.eq([_read("ppsspp", "AchievementsUnlockedPos"), _read("ppsspp", "AchievementsProgressPos"), _read("ppsspp", "AchievementsChallengePos")], ["2", "3", null], "one that shows keeps its place, a hidden one gets the usual one")
	Prefs.write(AchievementPopups.UNLOCKED, AchievementPopups.HIDE)
	AchievementPopups.set_up("ppsspp", dir)
	t.eq(_read("ppsspp", "AchievementsUnlockedPos"), "-1", "hidden")
	Prefs.write(AchievementPopups.UNLOCKED, AchievementPopups.SHOW)
	AchievementPopups.set_up("ppsspp", dir)
	t.eq(_read("ppsspp", "AchievementsUnlockedPos"), "2", "and shown where it was before")
	_clean()
	AchievementPopups.set_up("ppsspp", dir)
	t.eq([_read("ppsspp", "AchievementsUnlockedPos"), _read("ppsspp", "AchievementsProgressPos")], ["2", "-1"], "taken back")


func now_() -> void:
	var dir := base + "/nothing"
	var all := func(id: String) -> Array: return AchievementSettings.PARTS.keys().map(func(p: String) -> String: return AchievementPopups.now(id, dir, p))
	t.eq(all.call("retroarch"), ["on", "on", "on", "off"], "RetroArch by itself has no sound")
	t.eq(all.call("pcsx2"), ["on", "on", "on", "on"], "PCSX2 by itself")
	t.eq(all.call("ppsspp"), ["on", "on", "on", "on"], "PPSSPP by itself")
	t.eq(all.call("dolphin"), ["", "partly", "on", "on"], "Dolphin by itself, without a setting for unlocked ones")


func signed_in() -> void:
	var look := func(id: String) -> Array: return AchievementLogin.look(id, base + "/" + id).values()
	for id: String in AchievementPopups.KEYS:
		t.wipe(base + "/" + id)
		t.eq(look.call(id), [false, false, false], id + ": never opened")
	_write("retroarch", "cheevos_enable = \"true\"\ncheevos_username = \"Ann\"\ncheevos_token = \"\"\n")
	t.eq(look.call("retroarch"), [false, true, true], "RetroArch: a name alone is not enough, and hardcore mode comes with achievements")
	_write("retroarch", "cheevos_enable = \"false\"\ncheevos_username = \"Ann\"\ncheevos_token = \"made-up\"\n")
	t.eq(look.call("retroarch"), [true, false, false], "RetroArch: signed in, and turned off")
	_write("pcsx2", "[Achievements]\nEnabled = true\nUsername = Ann\nChallengeMode = true\n")
	t.eq(look.call("pcsx2"), [false, true, true], "PCSX2: no token")
	EmulatorFiles.write(base + "/pcsx2/data/PCSX2/inis/secrets.ini", "[Achievements]\nToken = made-up\n")
	t.eq(look.call("pcsx2"), [true, true, true], "PCSX2 has it in a file of its own")
	_write("ppsspp", "\uFEFF[Achievements]\nAchievementsEnable = True\nAchievementsUserName = Ann\nAchievementsChallengeMode = False\n")
	EmulatorFiles.write(base + "/ppsspp/memstick/PSP/SYSTEM/ppsspp_retroachievements.dat", "")
	t.eq(look.call("ppsspp"), [false, true, false], "PPSSPP: an empty file is no token")
	EmulatorFiles.write(base + "/ppsspp/memstick/PSP/SYSTEM/ppsspp_retroachievements.dat", "made-up")
	t.eq(look.call("ppsspp"), [true, true, false], "PPSSPP")
	_write("dolphin", "[Achievements]\r\nEnabled = True\r\nUsername = Ann\r\nApiToken = made-up\r\n")
	t.eq(look.call("dolphin"), [true, true, true], "Dolphin, with hardcore mode unless it was turned off")


func pages() -> void:
	for id: String in AchievementPopups.KEYS:
		for facts: Dictionary in [{"in": false, "on": false, "hardcore": false}, {"in": true, "on": true, "hardcore": true}]:
			var text := AchievementLogin.page(id, facts, {})
			t.eq([text.contains("%"), text.contains("1. "), text.contains("ardcore mode is on") == facts.hardcore, text.contains("made-up")], [false, true, true, false], id + " says how, and about hardcore mode")
	for id: String in AchievementLogin.PLACE:
		var hard := AchievementLogin.page(id, {"in": true, "on": true, "hardcore": true}, {})
		t.eq(hard.contains("turn it off in %s under %s." % [Emulators.name_of(id), AchievementLogin.PLACE[id]]), true, "where to turn off hardcore mode in " + id)
	var here := WindowsEmulators.is_here()
	var at := "C:/Games/Dolphin/Dolphin.exe" if here else "/usr/bin/dolphin-emu"
	var opens := AchievementLogin.page("dolphin", {"in": false, "on": false, "hardcore": false}, {"dolphin": {"kind": "program", "at": at}})
	t.eq(opens.contains("\"%s\" -u \"" % (at.replace("/", "\\") if here else at)), true, "the line that opens Dolphin")
	t.eq([opens.contains(AchievementLogin.RUN_BOX), opens.contains(AchievementLogin.TERMINAL), opens.contains("{")], [here, not here, false], "and where to put it in")


func group() -> void:
	var library := RomLibrary.new()
	var tools := SettingsTools.new()
	var again := [0]
	tools.refresh = func() -> void: again[0] += 1
	var s := AchievementSettings.new(tools, library)
	var ids := func() -> Array: return s.rows().map(func(r: SettingRow) -> String: return r.id).filter(func(i: String) -> bool: return i != "")
	t.eq(ids.call(), ["none", "key"], "without an emulator")
	while s._looking:
		await t.process_frame
	Prefs.write("emulators/settings", {"retroarch": "ours", "dolphin": "ours", "ppsspp": "own"})
	library.installed = {"retroarch": {}, "dolphin": {}, "ppsspp": {}, "cemu": {}, "melonds": {}}
	s._looked = -AchievementSettings.FRESH
	s.rows()
	while s._looking:
		await t.process_frame
	t.eq([ids.call(), again], [["achievements/unlocked", "achievements/progress", "achievements/leaderboards", "achievements/sound", "retroarch", "ppsspp", "dolphin", "without", "key"], [1]], "a row for each part and each emulator, drawn again once they are known")
	var row := func(id: String) -> SettingRow: return s.rows().filter(func(r: SettingRow) -> bool: return r.id == id)[0]
	t.eq([row.call("retroarch").value, row.call("ppsspp").value, row.call("ppsspp").kind], ["Not signed in", "Uses your own settings", SettingRow.Kind.FACT], "the player's own settings are left alone")
	t.eq([row.call("achievements/unlocked").value, row.call("achievements/unlocked").below, row.call("achievements/unlocked").says.contains("Dolphin always")], ["As it is", "Set to show in RetroArch", true], "what it does now, and that Dolphin has no such setting")
	t.eq(row.call("achievements/sound").below, "Set to play in Dolphin, not in RetroArch", "they can differ")
	row.call("achievements/progress").turn(1)
	t.eq([Prefs.read("achievements/progress"), row.call("achievements/progress").below], ["show", "In RetroArch and Dolphin"], "chosen")
	row.call("achievements/progress").turn(-1)
	t.eq(Prefs._file.has_section_key("achievements", "progress"), false, "as it is again, as if never chosen")
	Prefs.write("emulators/settings", {})
	library.free()


func _one(id: int, title: String, game := "Moss Hollow", at := "2026-12-31 04:00:00") -> Dictionary:
	return {"AchievementID": float(id), "Title": title, "GameTitle": game, "Date": at}


func unlocked() -> void:
	var some := [_one(2, "Night owl", "Moss Hollow", "2026-12-31 04:10:00"), _one(1, "First steps"), _one(1, "First steps"), {"AchievementID": "x"}, 5, null]
	var got := RetroSession.read(some, [])
	t.eq(got.map(func(a: Dictionary) -> String: return a.title), ["First steps", "Night owl"], "each once, the oldest first, and no nonsense")
	var p := RetroSession.about(got)
	t.eq([p.title, p.detail, p.how], ["2 achievements unlocked", "Moss Hollow: First steps, Night owl.", "good"], "one message")
	t.eq(RetroSession.read(some, [got[0].key]).size(), 1, "one that was told is not told again")
	t.eq(RetroSession.about(RetroSession.read([_one(1, "Done!")], [])).title, "1 achievement unlocked", "just one")
	var many := RetroSession.read(range(1, 8).map(func(i: int) -> Dictionary: return _one(i, "No %d" % i, "Moss Hollow", "2026-12-31 04:0%d:00" % i)), [])
	t.eq(RetroSession.about(many).detail, "Moss Hollow: No 1, No 2, No 3, No 4 and 3 more.", "a long list is cut")
	t.eq([RetroSession.minutes(0), RetroSession.minutes(31), RetroSession.minutes(3600), RetroSession.minutes(1e9)], [1, 2, 61, 1440], "how far to look back")
	t.eq(RetroSession.uptime() > 0.0, true, "a clock that only goes forward")


class Service:
	extends Web
	var asked: Array[String] = []
	var answers := []

	func ask(url: String, _headers: PackedStringArray, done: Callable) -> void:
		asked.append(url)
		var a: Array = answers.pop_front() if not answers.is_empty() else [0, null]
		done.call(a[0], a[1])


func after_a_game() -> void:
	RetroSession.forget()
	Accounts.forget("retro")
	var web := Service.new()
	var retro := Retro.new()
	retro.web = web
	var said := []
	retro.answered.connect(func(how: String) -> void: said.append(how))
	var a := Activity.new()
	var s := RetroSession.new(a, retro)
	s.web = web
	t.root.add_child(s)
	s.ended(60)
	await t.create_timer(0.05).timeout
	t.eq(web.asked.size(), 0, "without a key nobody is asked")
	Accounts.write("retro", {"user": "Ann", "key": "k"})
	var look := func(code: int, json: Variant) -> void:
		web.answers = [[code, json]]
		s._ask(RetroSession.uptime() - 600)
	look.call(200, [_one(1, "First steps"), _one(2, "Night owl")])
	t.eq([a.earlier.size(), a.look().text, web.asked[0].contains("&m=11")], [1, "2 achievements unlocked", true], "told once, and only the time of the game is asked for")
	look.call(200, [_one(1, "First steps"), _one(2, "Night owl")])
	t.eq(a.earlier.size(), 1, "the next game does not tell them again")
	look.call(200, [_one(1, "First steps"), _one(2, "Night owl"), _one(3, "Third")])
	t.eq([a.earlier.size(), a.earlier[0].title], [2, "1 achievement unlocked"], "only the new one")
	said.clear()
	for answer: Array in [[200, []], [0, null], [500, null], [200, null]]:
		look.call(answer[0], answer[1])
	t.eq([a.earlier.size(), said], [2, []], "nothing new, no internet and trouble there are no message")
	look.call(404, {"message": "x"})
	t.eq(said, [], "a question it does not like says nothing about the key")
	look.call(401, {"message": "Unauthenticated."})
	t.eq([a.earlier.size(), said], [2, ["refused"]], "a key that is refused is told as always")
	Accounts.forget("retro")
	RetroSession.forget()
	s.free()
	a.free()
	retro.free()
	web.free()
