extends RefCounted
## Checks for files that must never get lost, on a system where taking the
## place of a file is two steps: the old one goes first. That is Windows, and
## these run everywhere, with a stand-in for the renaming.

var t: SceneTree
var base := OS.get_user_data_dir() + "/test-safe"
## How many times the second step fails, as if a virus scanner had the file.
var held := 0
## How many of them were asked for.
var asked := 0


func _init(runner: SceneTree) -> void:
	t = runner


func run() -> void:
	var was := [SafeFile.in_two_steps, SafeFile.failed]
	SafeFile.in_two_steps = true
	SafeFile.failed = Callable()
	SafeFile.stand_in = _rename
	what_counts()
	held_for_a_moment()
	never_free()
	private_ones()
	at_the_start()
	SafeFile.stand_in = Callable()
	SafeFile.in_two_steps = false
	elsewhere()
	SafeFile.in_two_steps = was[0]
	SafeFile.failed = was[1]
	t.wipe(base)


## As Godot does it on Windows.
func _rename(from: String, to: String) -> Error:
	asked += 1
	if FileAccess.file_exists(to) and DirAccess.remove_absolute(to) != OK:
		return FAILED
	if held > 0:
		held -= 1
		return FAILED
	return DirAccess.rename_absolute(from, to)


func _text(path: String) -> String:
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else "none"


func _both(path: String) -> Array:
	return [_text(path), _text(path + SafeFile.PART)]


func what_counts() -> void:
	t.eq([SafeFile.is_lost(false, true), SafeFile.is_lost(true, true), SafeFile.is_lost(true, false), SafeFile.is_lost(false, false)], [true, false, false, false], "the new file counts only when the real one is gone")
	var f := base + "/a.txt"
	t.put(f, "good")
	t.put(f + SafeFile.PART, "half writ")
	t.eq([SafeFile.mend(f), _both(f)], [true, ["good", "half writ"]], "one that lies beside the real one never wins")
	DirAccess.remove_absolute(f)
	t.put(f + SafeFile.PART, "")
	t.eq([SafeFile.mend(f), _text(f)], [true, "none"], "nor does an empty one count")
	t.put(f + SafeFile.PART, "whole")
	t.eq([SafeFile.mend(f), _both(f)], [true, ["whole", "none"]], "without the real one it gets its name")


func held_for_a_moment() -> void:
	var f := base + "/b.txt"
	t.put(f, "old")
	held = 2
	t.eq([SafeFile.write_text(f, "new"), _both(f)], [true, ["new", "none"]], "a file that is held for a moment gets its place after that")
	t.eq([SafeFile.move(f + SafeFile.PART, f), _text(f)], [true, "new"], "one that has its place already is not taken away")


func never_free() -> void:
	var f := base + "/c.txt"
	t.put(f, "old")
	held = 1000
	t.eq([SafeFile.write_text(f, "new"), _both(f)], [false, ["none", "new"]], "if that does not end, the whole new one stays")
	t.eq([SafeFile.write_text(f, "newer"), _both(f)], [false, ["none", "new"]], "and is not written over while it is the only one")
	held = 0
	t.eq([SafeFile.write_text(f, "newest"), _both(f)], [true, ["newest", "none"]], "later it goes on as usual")
	held = 1000
	t.eq([SafeFile.write_text(base + "/first.txt", "x"), _both(base + "/first.txt")], [false, ["none", "none"]], "where there was nothing, nothing is left behind")
	held = 0


func private_ones() -> void:
	if OS.get_name() != "Linux":
		return
	var f := base + "/key.txt"
	t.put(f, "old")
	held = 1000
	SafeFile.write_text(f, "key", true)
	held = 0
	var only_mine := FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER
	t.eq(FileAccess.get_unix_permissions(f + SafeFile.PART), only_mine, "a private file is private while it waits")
	SafeFile.mend(f)
	t.eq([_text(f), FileAccess.get_unix_permissions(f)], ["key", only_mine], "and once it is back")


## Uchii ended between the two steps: each of these is only there under its
## other name.
func at_the_start() -> void:
	var g: Game = load("res://tests/save_rule_tests.gd").game()
	var disc: Game = load("res://tests/ps2_made.gd").game("/roms/ps2/Moon.iso")
	var log_file := base + "/play_log.json"
	var plays_file := base + "/rom_plays.json"
	var notes_file := base + "/saves.json"

	Prefs.write("home/places", {"4": {"steam:1": [2, 1]}})
	var places: Variant = Prefs.read("home/places")
	_cut(Prefs.FILE)
	Prefs._file = null
	t.eq(Prefs.read("home/places"), places, "the settings and the home places come back")
	Prefs.remove("home/places")

	Accounts.write("retro", {"user": "Ann", "key": "made-up"})
	_cut(Accounts.FILE)
	Accounts._file = null
	t.eq(Accounts.read("retro", "key"), "made-up", "the keys come back")
	if OS.get_name() == "Linux":
		t.eq(FileAccess.get_unix_permissions(Accounts.FILE), FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER, "still only for this player")
	Accounts.forget("retro")

	KeptState.change(func(all: Dictionary) -> void:
		all.games[g.key()] = {"now": {"with": "ra:snes9x", "at": "5"}}
		all.games[disc.key()] = {"now": {"with": "pcsx2", "disc": "SLES-00001 (0123ABCD)"}, "own": ["BESLES-00001GAME"]})
	_cut(KeptState.NOTES)
	t.eq([KeptState.of(KeptState.notes(), g).get("now", {}).get("at"), KeptState.of(KeptState.notes(), disc).get("own")], ["5", ["BESLES-00001GAME"]], "the last places come back, of a PlayStation 2 as well")
	DirAccess.remove_absolute(KeptState.NOTES)

	RomResume.note("ra:snes9x", g, 3)
	_cut(RomResume.NOTES)
	t.eq(RomResume._notes().get(g.key(), {}).get("slot"), "3", "the state saved last comes back")
	DirAccess.remove_absolute(RomResume.NOTES)

	var notes := SaveNotes.new(notes_file)
	for id: String in ["snes/Moon", "ps2/Moon"]:
		notes.keep(id, notes.of(id).merged({"id": 7}, true))
	_cut(notes_file)
	notes = SaveNotes.new(notes_file)
	t.eq([notes.of("snes/Moon").id, notes.of("ps2/Moon").id], [7, 7], "what is known about the saves on the server comes back")

	RommRecord.keep_parts("/made/up", 9)
	_cut(RommRecord.FILE)
	RommRecord._data = {}
	t.eq(RommRecord._with(func(d: Dictionary) -> Variant: return d.parts.get("/made/up")), 9, "what was downloaded comes back")
	RommRecord.forget_parts("/made/up")

	var job := SendJob.of(g)
	SendJob.keep_all("http://nas", [job] as Array[SendJob])
	job.next = 4
	job.upload = "0123456789abcdef0123456789abcdef"
	SendJob.keep_now("http://nas", job)
	_cut(SendJob.FILE)
	_cut(SendJob.NOW)
	t.eq([SendJob.read_all("http://nas").map(func(j: SendJob) -> String: return j.key), FileAccess.file_exists(SendJob.NOW)], [[g.key()], true], "what is being sent comes back")
	t.put(ProjectSettings.globalize_path(SendJob.FILE + SafeFile.PART), _text(SendJob.FILE))
	SendJob.keep_all("http://nas", [] as Array[SendJob])
	t.eq(SendJob.read_all("http://nas").size(), 0, "but not once it is done")

	var plays := RomPlays.new(plays_file)
	plays.add(g, 120, 1000)
	_cut(plays_file)
	RomPlays.new(plays_file).dress([g] as Array[Game])
	t.eq([g.minutes, g.last_played], [2, 1000], "the play times come back")

	var days := PlayLog.new(log_file)
	days.note([g] as Array[Game], int(Time.get_unix_time_from_datetime_string("2026-12-20")), 0)
	_cut(log_file)
	t.eq(PlayLog.new(log_file)._seen.get(g.key()), 2.0, "and those of each day")

	InGame._note(g, "mark")
	_cut(InGame.LOADING)
	t.eq(InGame._loading().get(g.key()), "mark", "and what was being loaded")
	InGame._note(g, "")
	DirAccess.remove_absolute(InGame.LOADING)


func _cut(path: String) -> void:
	t.eq(DirAccess.rename_absolute(path, path + SafeFile.PART), OK, path.get_file() + " is there")


## Linux does it in one step, so what lies there was never whole.
func elsewhere() -> void:
	var f := base + "/d.txt"
	t.put(f + SafeFile.PART, "half writ")
	t.eq([SafeFile.mend(f), _both(f)], [true, ["none", "half writ"]], "in one step nothing is mended")
	asked = 0
	t.eq([SafeFile.write_text(f, "x"), _both(f), asked], [true, ["x", "none"], 0], "and written as before")
