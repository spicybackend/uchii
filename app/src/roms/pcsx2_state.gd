class_name Pcsx2State
## The state PCSX2 writes when it shuts down, and when a game may start with it.
## KeptState has the rest: where such states are and what happens to old ones.
##
## A state of a PlayStation 2 does not hold the memory cards, and all games
## share the same ones. So what is on them is looked at folder by folder, see
## Ps2Card. NOTES.md says why this loses nothing.

const ID := "pcsx2"
## PCSX2's own name for it: "SLES-12345 (0123ABCD).resume.p2s".
const END := ".resume.p2s"
## A slot of the player: "SLES-12345 (0123ABCD).01.p2s".
const SLOT := "\\.[0-9]{2}\\.p2s$"
## It is packed under such a name first, which stays when it is cut short.
const HALF := "\\.resume\\.p2s\\.(?!backup$)[A-Za-z0-9]{6,8}(\\.part)?$"
## Whoever is not in the game after this long never got there, in milliseconds.
const NO_START := 20000
## A crash later than this, once it was in the game, is not about the state.
const CRASH := 10000
const FAULT := "ReportErrorAsync"
## The last part of a state it goes on from.
const TAKEN := "Loading GS"


static func folder() -> String:
	return ProjectSettings.globalize_path("user://saves/ps2/states")


static func cards() -> String:
	return ProjectSettings.globalize_path("user://saves/ps2/memcards")


static func _data() -> String:
	return ProjectSettings.globalize_path("user://emulators/pcsx2/data/PCSX2")


static func _ini(section: String, key: String) -> String:
	var v: Variant = EmulatorFiles.read(_data() + "/inis/PCSX2.ini", section, key)
	return str(v) if v != null else ""


static func is_possible() -> bool:
	return Emulators.uses_ours(ID)


## With RetroAchievements' hardcore mode it can load no state, and asks about
## that at the start.
static func is_hardcore() -> bool:
	return _ini("Achievements", "Enabled") == "true" and _ini("Achievements", "ChallengeMode") == "true"


## The one that ran last, "v2.8.2", or "". Its log begins with that.
static func version() -> String:
	var log_ := _data() + "/logs/emulog.txt"
	var f := FileAccess.open(log_, FileAccess.READ) if FileAccess.file_exists(log_) else null
	var m := RegEx.create_from_string("PCSX2 (v?[0-9][0-9A-Za-z.\\-]*)").search(f.get_buffer(4096).get_string_from_utf8()) if f else null
	return m.get_string(1).left(50) if m else ""


# ---- states for other devices


## What is in a state beside the game: the number of its form, the disc, and its
## picture.
const FORM := "PCSX2 Savestate Version.id"
const PICTURE := "Screenshot.png"
const TAG := " \\(pcsx2 ([0-9a-f]{8}) ([A-Z]{4}-[0-9]{5}) ([0-9A-F]{8})\\)"

## The form that the PCSX2 here writes, "9a590000", or "" while nobody knows.
static var form_here := ""


## Looks that up in the log, where PCSX2 says it at each start. For a worker.
static func look_for_form() -> void:
	var log_ := _data() + "/logs/emulog.txt"
	var f := FileAccess.open(log_, FileAccess.READ) if FileAccess.file_exists(log_) else null
	var m := RegEx.create_from_string("Savestate version: 0x([0-9a-fA-F]{1,8})\\b").search(f.get_buffer(8192).get_string_from_utf8()) if f else null
	form_here = m.get_string(1).to_lower().lpad(8, "0") if m else ""


## By PCSX2's own rule: the first half has to be the same, and the whole not
## newer than its own. Where that is not known, PCSX2 itself says no at the start.
static func takes(form: String) -> bool:
	return form_here == "" or (form.left(4) == form_here.left(4) and form.hex_to_int() <= form_here.hex_to_int())


## For the name of a state on a server, so that nobody has to fetch it to learn
## that it is of no use. "" when it is not known well enough to be sent.
static func tag(state: String, disc_: String) -> String:
	var z := Pcsx2Zip.open(state) if disc_ != "" else null
	var form: Variant = z.read(FORM) if z else null
	var out := " (pcsx2 %08x %s)" % [form.decode_u32(0), disc_.replace("(", "").replace(")", "")] if form != null and form.size() >= 4 else ""
	return out if not tagged(out).is_empty() else ""


## `[form, "SLES-12345 (0123ABCD)"]` of what `tag` said, or nothing.
static func tagged(name_: String) -> Array:
	var m := RegEx.create_from_string(TAG).search(name_)
	return [m.get_string(1), "%s (%s)" % [m.get_string(2), m.get_string(3)]] if m else []


static func picture(state: String) -> PackedByteArray:
	var z := Pcsx2Zip.open(state)
	var out: Variant = z.read(PICTURE) if z else null
	return out if out != null else PackedByteArray()


## What the server calls this state, see Pcsx2Zip. Reading it all takes a moment,
## so it is done once for each.
static var _words := {}


static func word(state: String, md5: String) -> String:
	if not _words.has(md5):
		var z := Pcsx2Zip.open(state)
		_words = _words.merged({md5: z.word() if z else ""})
	return _words[md5]


## What is known about the disc of a state of `game`, or "".
static func disc_of(game: Game, sum: String) -> String:
	var its := KeptState.of(KeptState.notes(), game)
	for part: String in ["now", "again", "before"]:
		var n: Variant = its.get(part)
		if n is Dictionary and n.get("sum") == sum:
			return StoreFiles.text(n, "disc")
	return ""


## The place the game was closed at, if it still belongs to what is on the cards
## and is the newest, also when the player does not start with it. Never a slot
## of the player.
static func place(game: Game) -> String:
	var out := _newest(game) if is_possible() and not is_hardcore() else ""
	return out if out.get_base_dir() != folder() else ""


## For one from another device, which lies with its save in its place now.
static func about_fetched(state: String, disc_: String) -> Dictionary:
	return {"disc": disc_, "fits": "yes", "cards": Ps2Card.marks(cards()), "in": _slots_in_use(), "sum": SafeFile.sum(state)}


# ---- what it wrote


## The one from a time that began at `since` and was over at `until`, if that is
## known, or "". PCSX2 names it after the disc, which the player can change, so
## that alone does not tell which game of ours it was. `had`: what `left_there`
## said as the game began. Then a file that is new or another one now is from
## this time, whatever the clock says: it can be set back at any moment. `serial`:
## the number of the game's disc, which wins if there are several.
static func fresh(since: int, until := 0, had: Variant = null, serial := "") -> String:
	var best := ""
	var best_is := []
	var now := Time.get_unix_time_from_system()
	var there := left_there()
	for f: String in there:
		var at := FileAccess.get_modified_time(folder() + "/" + f)
		var is_new: bool = had.get(f) != there[f] if had is Dictionary else at >= since and at <= now
		var this := [serial != "" and f.begins_with(serial + " "), at]
		if is_new and (until == 0 or at < until) and (best == "" or this > best_is):
			best = folder() + "/" + f
			best_is = this
	return best


## `{ file: its time and size }` of such states that nobody has taken in.
static func left_there() -> Dictionary:
	var out := {}
	for f in _files():
		if f.ends_with(END):
			out[f] = "%d %d" % [FileAccess.get_modified_time(folder() + "/" + f), FileAccess.get_size(folder() + "/" + f)]
	return out


static func _files() -> PackedStringArray:
	return DirAccess.get_files_at(folder()) if DirAccess.dir_exists_absolute(folder()) else PackedStringArray()


## It writes one now, under its last name or the one before.
static func is_written() -> bool:
	for f in _files():
		if f.contains(END) and Time.get_unix_time_from_system() - FileAccess.get_modified_time(folder() + "/" + f) < 3.0:
			return true
	return false


## Takes away what was left half made. Only while PCSX2 does not run.
static func tidy() -> void:
	var half := RegEx.create_from_string(HALF)
	for f in _files():
		if half.search(f):
			DirAccess.remove_absolute(folder() + "/" + f)


## A state is a zip, whose list is at its very end. PCSX2 gives it its name only
## when it is done, so this is about copies and drives that fail.
static func is_whole(path: String) -> bool:
	const LIST := 0x02014b50
	const OVER := 0x06054b50
	var f := FileAccess.open(path, FileAccess.READ) if FileAccess.file_exists(path) else null
	if f == null or f.get_length() < 22 or f.get_32() != 0x04034b50:
		return false
	f.seek(f.get_length() - 22)
	var end := f.get_buffer(22)
	if end.decode_u32(0) != OVER or end.decode_u16(10) == 0:
		return false
	var long := end.decode_u32(12)
	var at := end.decode_u32(16)
	if at + long + 22 != f.get_length():
		return false
	f.seek(at)
	var list := f.get_buffer(long)
	return list.size() >= 46 and list.decode_u32(0) == LIST and _has(list, "eeMemory.bin")


static func _has(list: PackedByteArray, name_: String) -> bool:
	var at := 0
	while at + 46 <= list.size():
		var long := list.decode_u16(at + 28)
		if list.slice(at + 46, at + 46 + long).get_string_from_ascii() == name_:
			return true
		at += 46 + long + list.decode_u16(at + 30) + list.decode_u16(at + 32)
	return false


# ---- what is noted with it


## The disc the last game began with, "SLES-12345 (0123ABCD)", from PCSX2's log.
## "" when it says nothing about that time.
static func disc(since: int) -> String:
	var log_ := _data() + "/logs/emulog.txt"
	if not FileAccess.file_exists(log_) or FileAccess.get_modified_time(log_) < since:
		return ""
	var serial := ""
	var f := FileAccess.open(log_, FileAccess.READ)
	# It is near the top.
	for i in 400:
		if f == null or f.eof_reached():
			break
		var line := f.get_line()
		line = line.substr(line.find("]") + 1).strip_edges()
		if line.begins_with("Serial: "):
			serial = line.trim_prefix("Serial: ")
		elif line.begins_with("CRC: ") and serial != "":
			return "%s (%s)" % [serial, line.trim_prefix("CRC: ")]
	return ""


## What was in PCSX2 when this state was made, for the notes. `its` is all that
## is known about the game. If the player changed the disc, this does not fit
## the one the game starts with. `late`: another game ran since, and nobody knows
## what was on the cards before.
static func about(state: String, since: int, now: Dictionary, late := false) -> Dictionary:
	var name_ := state.get_file().trim_suffix(END)
	return {"disc": name_, "fits": "yes" if disc(since) == name_ and not late else "no", "cards": now, "in": _slots_in_use(), "sum": SafeFile.sum(state)}


## `own`: a file with settings for one game, which count first.
static func _slots_in_use(own := "") -> String:
	var out := []
	for n: int in [1, 2]:
		var said := ["Slot%d_Enable" % n, "Slot%d_Filename" % n].map(func(key: String) -> Variant:
			var v: Variant = EmulatorFiles.read(own, "MemoryCards", key) if own != "" else null
			return v if v != null else EmulatorFiles.read(_data() + "/inis/PCSX2.ini", "MemoryCards", key))
		# A name that is there but empty is a card that was taken out.
		out.append("" if said[0] == "false" else said[1] if said[1] != null else "Mcd%03d.ps2" % n)
	return "|".join(out)


static func can_read_slots() -> bool:
	var dir := _data() + "/gamesettings"
	var files := [_data() + "/inis/PCSX2.ini"] + Array(DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray()).filter(func(f: String) -> bool: return f.get_extension() == "ini").map(func(f: String) -> String: return dir + "/" + f)
	return files.all(func(f: String) -> bool: return not FileAccess.file_exists(f) or SafeFile.whole(f) != null)


## `{ number of the disc: its slots }` of the games that the player gave other
## cards than the rest, in PCSX2's settings for one game. Those are in
## "SLES-12345_0123ABCD.ini".
static func own_slots() -> Dictionary:
	var out := {}
	var dir := _data() + "/gamesettings"
	var cards_of := func(slots: String) -> Array:
		var names := Array(slots.split("|", false))
		names.sort()
		return names
	for f in DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray():
		var serial := Ps2Disc.clean(f.get_slice("_", 0)) if f.get_extension() == "ini" else ""
		var slots := _slots_in_use(dir + "/" + f) if serial != "" else ""
		# The same two the other way round are no others.
		if serial != "" and cards_of.call(slots) != cards_of.call(_slots_in_use()):
			out[serial] = slots
	return out


## Folders on the cards that this game has written, as far as Uchii saw. Some
## have the number of another game.
static func add_own(its: Dictionary, before: Variant, now: Dictionary) -> void:
	var changed: Variant = Ps2Card.changed(before, now) if before is Dictionary else null
	var own: Array = its.own if its.get("own") is Array else []
	for f: String in changed if changed != null else []:
		if f not in own:
			own.append(f)
	its.own = own


# ---- starting


## The state to start `game` with, or "".
static func to_start(game: Game) -> String:
	return _newest(game) if RomResume.is_on(game) and is_possible() and not is_hardcore() else ""


static func _newest(game: Game) -> String:
	var its := KeptState.of(KeptState.notes(), game)
	var now := Ps2Card.marks(cards())
	var best := ""
	var best_at := 0
	## The newest slot when `best` was made, which is no newer whatever its time
	## says, see KeptState._about.
	var slot_then := ""
	var newest_slot := 0
	for pair: Array in [["again", KeptState.again(game)], ["now", KeptState.file(game)], ["before", KeptState.older(game)], ["slot", ""]]:
		var n: Variant = its.get(pair[0])
		if not n is Dictionary or not n.get("disc") is String:
			continue
		newest_slot = maxi(newest_slot, _slot_at(n.disc))
		var path: String = pair[1] if pair[1] != "" else folder() + "/" + StoreFiles.text(n, "file")
		# The second copy is for when the last one is damaged. Going further
		# back for any other reason would surprise the player.
		if pair[0] == "before" and its.get("now") is Dictionary and _is_sound(its.now, KeptState.file(game)):
			continue
		if int(n.at) > best_at and not (pair[0] == "slot" and n.at == slot_then) and _fits(its, n, path, now):
			best = path
			best_at = int(n.at)
			if pair[0] != "slot":
				slot_then = StoreFiles.text(n, "slot_at")
	# A newer one that the player saved in PCSX2 is not known well enough.
	return best if best_at >= newest_slot or slot_then == str(newest_slot) else ""


## PCSX2 loads a damaged state without a word, and the game is broken then.
static func _is_sound(n: Dictionary, path: String) -> bool:
	return is_whole(path) and SafeFile.sum(path) == n.get("sum")


static func _slot_at(disc_: String) -> int:
	var slot := RegEx.create_from_string(SLOT)
	var out := 0
	for f in _files():
		if f.begins_with(disc_ + ".") and slot.search(f):
			out = maxi(out, FileAccess.get_modified_time(folder() + "/" + f))
	return out


## Nothing that could be this game's has changed on the cards since.
static func _fits(its: Dictionary, n: Dictionary, path: String, now: Dictionary) -> bool:
	if n.get("with") != ID or n.get("fits") != "yes" or n.get("in") != _slots_in_use() or not n.get("cards") is Dictionary:
		return false
	if str(FileAccess.get_modified_time(path)) != n.get("at") or not _is_sound(n, path):
		return false
	var changed: Variant = Ps2Card.changed(n.cards, now)
	var own: Array = its.own if its.get("own") is Array else []
	var serial: String = n.disc.get_slice(" ", 0)
	return changed != null and changed.all(func(f: String) -> bool: return f not in own and Ps2Card.is_of_another(f, serial))


## PCSX2 ended by itself instead of going on there, or crashed on it. That is what it does when a
## state is from a version it does not know.
static func did_not_load(took: int, code: int) -> bool:
	if took > NO_START:
		return false
	if took < (CRASH if code != 0 else RomPlayer.TOO_SHORT):
		return true
	var log_ := _data() + "/logs/emulog.txt"
	var text := FileAccess.get_file_as_string(log_) if FileAccess.file_exists(log_) else TAKEN
	return not text.contains(TAKEN) or text.find(FAULT, text.rfind(TAKEN)) >= 0


# ---- the slots


## The slot that was saved last, `[file name, when]`.
static func last_slot() -> Array:
	var slot := RegEx.create_from_string(SLOT)
	var out := ["", 0]
	for f in _files():
		var at := FileAccess.get_modified_time(folder() + "/" + f)
		if slot.search(f) and at > out[1]:
			out = [f, at]
	return out


## Notes a state the player has just asked for, once it is there. `was`: what
## `last_slot` said before. For a worker.
static func note_slot(game: Game, was: Array, since: int) -> bool:
	for i in 100:
		OS.delay_msec(100)
		var got := last_slot()
		if got != was and is_whole(folder() + "/" + got[0]):
			var now := Ps2Card.marks(cards())
			var note := about(folder() + "/" + got[0], since, now)
			note.disc = RegEx.create_from_string(SLOT).sub(got[0], "")
			note.fits = "yes" if disc(since) == note.disc else "no"
			note.merge({"with": ID, "at": str(got[1]), "file": got[0]})
			KeptState.change(func(all: Dictionary) -> void:
				var its := KeptState.of(all, game)
				its.slot = note
				all.games[game.key()] = its)
			return true
	return false
