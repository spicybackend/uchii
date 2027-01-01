class_name SavesHere
extends RefCounted
## What every emulated game has saved on this device, for the list of saves. It
## only ever reads, and all of it on a worker: hundreds of files are opened, as
## a file with nothing in it is no save.

## `found`: see `read`.
signal told(found: Dictionary)
## `{ key: MD5 of the state that counts, or "" }` of those that were asked for.
signal marked(states: Dictionary)

## Beside those of SaveUnit, these name a save after the file of its game. The
## others keep all of them together, or in folders with names of their own.
const BY_NAME: Array[String] = ["nds"]
## From here on slots are links of KeptStart.
const SPARE := 995

## `{ file: [time, size, MD5] }`. States are large, and seldom change.
static var _sums := {}

## Set for the worker when nobody waits for it any more.
var _stop := [false]


## What one game has here.
class One:
	## The game's own save. `size` is 0 when there is none.
	var size := 0
	var at := 0
	## What it is, in the word SaveUnit has for it.
	var word := ""
	## The slot of the memory card it is on, for a PlayStation 2.
	var card := 0
	var card_file := ""
	## Why it cannot go to a server, as SaveUnit says it.
	var why := ""
	## The place that was kept when the game was closed.
	var closed_at := 0
	var closed_size := 0
	## `[number, when]` of the slots with a state.
	var slots := []
	## How many earlier saves there are.
	var earlier := 0
	## Another game here has the same name, and so the same save.
	var is_shared := false

	func is_any() -> bool:
		return size > 0 or closed_at > 0 or not slots.is_empty() or earlier > 0

	func newest_slot() -> Array:
		return slots.reduce(func(best: Array, s: Array) -> Array: return s if s[1] > best[1] else best, [0, 0])


## Whether the saves of a system can be told apart by game.
static func can_tell(system: String) -> bool:
	return SaveUnit.ENDS.has(system) or system in BY_NAME


# ---- on a worker


## `parts`: what RommLibrary.parts gives, or empty without a server.
func look(games: Array[Game], parts: Array) -> void:
	stop()
	_stop = [false]
	WorkerThreadPool.add_task(SavesHere._look.bind(get_instance_id(), games.duplicate(), parts, _stop))


## `games`: `[game, choice]` each.
func mark(games: Array) -> void:
	WorkerThreadPool.add_task(SavesHere._mark.bind(get_instance_id(), games, _stop))


func stop() -> void:
	_stop[0] = true


static func _look(id: int, games: Array[Game], parts: Array, stopped: Array) -> void:
	var out := read(games, stopped)
	out.merge(on_server(parts))
	_hand.call_deferred(id, "told", out, stopped)


static func _mark(id: int, games: Array, stopped: Array) -> void:
	var out := {}
	for one: Array in games:
		if stopped[0]:
			return
		out[one[0].key()] = state_of(one[0], one[1])
	_hand.call_deferred(id, "marked", out, stopped)


static func _hand(id: int, what: String, found: Dictionary, stopped: Array) -> void:
	var s := instance_from_id(id) as SavesHere
	if s and not stopped[0]:
		s.emit_signal(what, found)


## `{ here, ids, together }`: `here` is `{ key: One }` of the games with
## something, `ids` `{ SaveNotes.id_of: key }` of all, and `together` has the
## systems with files that nobody can tell apart.
static func read(games: Array, stopped := [false]) -> Dictionary:
	var by := {}
	var ids := {}
	for g: Game in games:
		by.get_or_add(g.system, []).append(g)
		ids[SaveNotes.id_of(g)] = g.key()
	var here := {}
	var together := {}
	for system: String in by:
		if stopped[0]:
			break
		_read_system(system, by[system], here, stopped)
		if not can_tell(system) and _has_file("user://saves/" + system, [GameSaves.MOST]):
			together[system] = true
	return {"here": here, "ids": ids, "together": together}


static func _read_system(system: String, games: Array, here: Dictionary, stopped: Array) -> void:
	var root := "user://saves/" + system
	var saves := _names(root + "/saves")
	var states := _names(root + "/states")
	var closed := _names(root + "/closed")
	var earlier := _folders("%s/%s" % [SaveShelf.ROOT, system])
	var cards: Ps2Saves = null
	if system == "ps2":
		Ps2Disc.learn(games.map(func(g: Game) -> Array: return [g.path, ""]))
		cards = Ps2Saves.open()
		Pcsx2State.look_for_form()
	if saves.is_empty() and states.is_empty() and closed.is_empty() and earlier.is_empty() and cards == null:
		return
	var stems := {}
	for g: Game in games:
		var files: Dictionary = stems.get_or_add(SaveUnit.stem(g.path), {})
		files[g.path.get_file()] = true
	var own := _by_stem(saves, stems) if system in BY_NAME else {}
	var slots := _slots(states, stems, root + "/states")
	var notes := KeptState.notes() if system == "ps2" else {}
	for g: Game in games:
		if stopped[0]:
			return
		var stem := SaveUnit.stem(g.path)
		var o := One.new()
		if SaveUnit.ENDS.has(system):
			if cards or SaveUnit.ENDS[system].any(func(end: String) -> bool: return saves.has(stem + "." + end)):
				_read_unit(o, g, cards)
			if not earlier.is_empty() and earlier.has(SaveShelf.folder(system, stem).get_file()):
				o.earlier = SaveShelf.all(system, stem).size()
		elif own.has(stem):
			_read_named(o, system, own[stem])
		if closed.has(stem + ".state"):
			var file := "%s/closed/%s.state" % [root, stem]
			o.closed_at = FileAccess.get_modified_time(file)
			o.closed_size = maxi(0, FileAccess.get_size(file))
		o.slots = slots.get(stem, []) if system != "ps2" else _discs(states, KeptState.of(notes, g), root + "/states")
		o.is_shared = stems[stem].size() > 1
		if o.is_any():
			here[g.key()] = o


static func _read_unit(o: One, g: Game, cards: Ps2Saves = null) -> void:
	var now := SaveUnit.read(g.system, g.path, g.key(), "", false, cards)
	o.card = now.card
	o.card_file = now.card_file
	o.word = now.save
	o.why = now.why
	o.at = now.at
	for end: String in now.files:
		o.size += now.files[end].size() if end != SaveUnit.PACK else Ps2Pack.size(now.files[end])
	if now.why == "large" and cards == null:
		for end: String in SaveUnit.ENDS[g.system]:
			var file := SaveUnit.file_of(g.system, SaveUnit.stem(g.path), end)
			if not now.files.has(end) and FileAccess.file_exists(file) and FileAccess.get_size(file) > SaveUnit.MOST:
				o.size += FileAccess.get_size(file)
				o.at = maxi(o.at, FileAccess.get_modified_time(file))


static func _read_named(o: One, system: String, files: Array) -> void:
	for f: String in files:
		var path := SaveUnit.folder(system) + "/" + f
		var size := FileAccess.get_size(path)
		if size > 0 and (size > SaveUnit.MOST or not SaveUnit.is_blank(system, FileAccess.get_file_as_bytes(path))):
			o.size += size
			o.at = maxi(o.at, FileAccess.get_modified_time(path))


## `{ stem: [file] }`. A name can have dots of its own, so the longest that is a
## game counts: "Moon.v2.sav" is not of "Moon" if there is a "Moon.v2".
static func _by_stem(files: Dictionary, stems: Dictionary) -> Dictionary:
	var out := {}
	for f: String in files:
		var stem := f.get_basename()
		# What is only half written.
		if f.get_extension() in ["new", "coming"]:
			continue
		while not stems.has(stem) and stem.contains("."):
			stem = stem.get_basename()
		if stems.has(stem):
			out.get_or_add(stem, []).append(f)
	return out


## `{ stem: [[number, when]] }` of RetroArch and melonDS.
static func _slots(files: Dictionary, stems: Dictionary, dir: String) -> Dictionary:
	var out := {}
	var shape := RegEx.create_from_string("^(.+)\\.(?:state(\\d*)|ml(\\d))$")
	for f: String in files:
		var m := shape.search(f)
		if m and stems.has(m.get_string(1)):
			var n := int(m.get_string(2) + m.get_string(3))
			if n < SPARE:
				out.get_or_add(m.get_string(1), []).append([n, FileAccess.get_modified_time(dir + "/" + f)])
	for stem: String in out:
		out[stem].sort()
	return out


## PCSX2 names its states after the disc. Which disc a game is was noted when it
## ran, and only then is it known.
static func _discs(files: Dictionary, its: Dictionary, dir: String) -> Array:
	var discs := {}
	for part: String in ["now", "before", "slot", "again"]:
		var n: Variant = its.get(part)
		if n is Dictionary and n.get("disc") is String and n.disc != "" and n.get("fits") == "yes":
			discs[n.disc] = true
	var out := []
	var slot := RegEx.create_from_string(Pcsx2State.SLOT)
	for f: String in files if not discs.is_empty() else {}:
		if slot.search(f) and discs.has(slot.sub(f, "")):
			out.append([int(f.trim_suffix(".p2s").right(2)), FileAccess.get_modified_time(dir + "/" + f)])
	out.sort()
	return out


static func _names(dir: String) -> Dictionary:
	var out := {}
	for f in DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray():
		out[f] = true
	return out


static func _folders(dir: String) -> Dictionary:
	var out := {}
	for d in DirAccess.get_directories_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray():
		out[d] = true
	return out


## `left`: so many folders are looked into at most.
static func _has_file(dir: String, left: Array) -> bool:
	left[0] -= 1
	var d := DirAccess.open(dir) if left[0] >= 0 and DirAccess.dir_exists_absolute(dir) else null
	if d == null:
		return false
	return not d.get_files().is_empty() or Array(d.get_directories()).any(func(sub: String) -> bool: return sub.to_lower() not in GameSaves.NOT_IN and not d.is_link(sub) and _has_file(dir + "/" + sub, left))


## `{ files, away }`: `files` has for each game here the number of its file on
## the server, and `away` is `[game, number]` of those that are only there.
static func on_server(parts: Array) -> Dictionary:
	var files := {}
	var away := []
	if not parts.is_empty():
		var list: RommList = parts[0]
		var numbers: Array = parts[1].keys()
		# If it is there twice, the lowest counts, as in SaveIndex.
		numbers.sort()
		for n: int in numbers:
			if list.games.has(n) and not files.has(parts[1][n]):
				var g := RommGame.from(list.games[n])
				if not g.files.is_empty():
					files[parts[1][n]] = SaveTrip.main_file(g)
		for system: String in parts[2]:
			for g: RommGame in parts[2][system]:
				if not g.files.is_empty():
					away.append([g, SaveTrip.main_file(g)])
	return {"files": files, "away": away}


## The MD5 of the state that would go along with the save now, as SaveUnit.read
## has it.
static func state_of(g: Game, choice: String) -> String:
	var file: String = SaveState.find(choice, g).get("file", "")
	if file == "" or not FileAccess.file_exists(file) or FileAccess.get_size(file) > SaveUnit.MOST_STATE:
		return ""
	var now := [FileAccess.get_modified_time(file), FileAccess.get_size(file)]
	var known: Array = _sums.get(file, [])
	if known.slice(0, 2) != now:
		known = now + [SaveState.word(choice, file, FileAccess.get_md5(file))]
		_sums[file] = known
	return known[2]
