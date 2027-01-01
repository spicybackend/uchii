class_name Ps2Saves
extends RefCounted
## What one game has on the memory cards of a PlayStation 2, and how another
## save of it gets there. All games share the cards, and PCSX2 keeps the one it
## uses open. So nothing is ever written into a card: a changed copy is made
## beside it, read again and compared, and only then takes its name. The card
## from before is kept too.
##
## Only cards in PCSX2's usual form, a file with the bytes for finding errors,
## and only with Uchii's settings. Everything else is left alone. For a worker.

## Whole cards from before a change, for each card the last few.
const BEFORE := "user://earlier_cards"
const MOST := 3
## As much as surely fits on an empty card, with room for the folders.
const LARGEST := 7900 * 1024
## Why a game stays out of this, see SavesMenus.WHY.
const NO_DISC := "disc"
const TWICE := "twice"
const TWO_CARDS := "two_cards"
const ODD := "odd_card"
const LARGE := "large"
const OWN := "own_card"
const UNREAD := SaveUnit.UNREAD
const AWAY := "card_away"

## Stands in for `is_running` in the tests.
static var stand_in := Callable()


class Card:
	var path := ""
	var raw: PackedByteArray
	## Null when it cannot be read, or has nothing on it yet.
	var image: Ps2Image
	var is_new := false
	var is_missing := false
	## It is there, but nobody can say what is on it now.
	var is_unread := false
	## Only its changed copy is there, see `mend`.
	var is_away := false
	## It is a folder, and these are the folders in it.
	var names := PackedStringArray()
	var is_folder := false


class Found:
	## See Ps2Pack. Empty when there is none.
	var pack := PackedByteArray()
	## The card it is on, and its slot, 1 or 2.
	var card := ""
	var slot := 0
	var why := ""


var cards: Array[Card] = []
## `{ path: number of the disc }`, and how many games here have each number.
var _discs := {}
var _owners := {}
## See Pcsx2State.own_slots.
var _own := {}
## The settings of PCSX2 cannot be read now, so nobody knows which cards it uses.
var _is_unsure := false


## Both cards, read once. Good for asking about many games.
static func open() -> Ps2Saves:
	var out := Ps2Saves.new()
	out._owners = Ps2Disc.owners()
	out._is_unsure = not Pcsx2State.can_read_slots()
	out._own = Pcsx2State.own_slots()
	for serial: String in out._owners:
		for path: String in out._owners[serial]:
			out._discs[path] = serial
	out.cards = _read_all(in_use())
	return out


static func _read_all(paths: Array) -> Array[Card]:
	var out: Array[Card] = []
	for path: String in paths:
		out.append(_read(path) if path != "" else null)
	return out


## The files of slot 1 and 2, "" for one that is turned off or that lies
## somewhere we do not look.
static func in_use() -> Array:
	return _files(Pcsx2State._slots_in_use())


static func _files(slots: String) -> Array:
	return Array(slots.split("|")).map(func(n: String) -> String:
		return Pcsx2State.cards() + "/" + n if n != "" and n == n.get_file() and not n.contains("\\") and n not in [".", ".."] else "")


static func _read(path: String) -> Card:
	var c := Card.new()
	c.path = path
	if DirAccess.dir_exists_absolute(path):
		c.is_folder = true
		c.names = DirAccess.get_directories_at(path)
	elif not FileAccess.file_exists(path) and path.get_file() not in _names(path.get_base_dir()):
		c.is_new = true
		c.is_missing = true
	else:
		var raw_: Variant = SafeFile.whole(path)
		if raw_ == null:
			c.is_unread = true
			return c
		c.raw = raw_
		c.is_new = c.raw.is_empty() or (c.raw.size() == Ps2Image.NEW_SIZE and Ps2Image.is_unused(c.raw))
		if c.raw.size() % Ps2Image.APART == 0 and not c.is_new:
			c.image = Ps2Image.read(c.raw)
	c.is_away = _is_blank(c) and not path.ends_with(SavePlace.PART) and FileAccess.file_exists(path + SavePlace.PART)
	return c


## The list of a folder also has a file that cannot be asked about.
static func _names(dir: String) -> PackedStringArray:
	return DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray()


func find(path: String) -> Found:
	var out := Found.new()
	var serial: String = _discs.get(path, "")
	if serial == "":
		serial = Ps2Disc.of(path)
	if serial == "":
		out.why = NO_DISC
		return out
	# With cards of its own it is only looked at, so that the player sees the
	# save the game really has.
	var its := _read_all(_files(_own[serial])) if _own.has(serial) else cards
	for i in its.size():
		var c := its[i]
		if c == null or c.is_new:
			continue
		if c.is_folder:
			if Array(c.names).any(func(n: String) -> bool: return Ps2Card.is_of(n, serial)):
				out.why = ODD
			continue
		if c.image == null:
			out.why = ODD
			continue
		if not c.image.has(serial):
			continue
		var pack: Variant = c.image.take(serial) if c.image.is_sound(serial) else null
		if pack == null or Ps2Pack.read(pack) == null:
			# Also with more files than we can take along. It is a save all the
			# same, and nothing may take its place.
			out.why = ODD
			continue
		if out.card != "":
			out.why = TWO_CARDS
			continue
		out.pack = pack
		out.card = c.path
		out.slot = i + 1
	if _is_unsure or its.any(func(c: Card) -> bool: return c != null and c.is_unread):
		out.why = UNREAD
	if its.any(func(c: Card) -> bool: return c != null and c.is_away):
		out.why = AWAY
	if out.why == "" and out.pack.size() > LARGEST:
		out.why = LARGE
	if out.why == "" and _owners.get(serial, []).any(func(other: String) -> bool: return other != path):
		out.why = TWICE
	if _own.has(serial):
		out.why = OWN
	return out


## Whether the player has deleted the save of this game from a card that is in
## use. Only when something says so: the card still has the name of it, or it
## went while the last game ran. A new card, another one or an older copy of it
## says no such thing. `card`: the file it was on, "" when that is not known.
func is_deleted(path: String, card: String) -> bool:
	var serial: String = _discs.get(path, "")
	var is_its := func(f: String) -> bool: return Ps2Card.is_of(f, serial)
	if serial == "" or _is_unsure or _own.has(serial):
		return false
	var out := false
	for c in cards:
		if c == null or c.is_new and not c.is_away:
			continue
		if c.is_folder and not Array(c.names).any(is_its):
			continue
		if c.image == null or c.is_away or c.image.has(serial):
			# It is there, or nobody can say.
			return false
		var file := c.path.get_file()
		if card in ["", file]:
			out = out or c.image.deleted.any(is_its) or (not _is_blank(c) and KeptState.gone.get(file, []).any(is_its))
	return out


# ---- is somebody else at the cards


## Whether any PCSX2 runs, also one that the player started alone: nobody can
## tell from outside which cards it will open next.
static func is_running() -> bool:
	if stand_in.is_valid():
		return stand_in.call()
	if WindowsEmulators.is_here():
		var out := []
		# If it does not say, a card in use is locked there, see `_is_free`.
		return OS.execute("tasklist", ["/NH", "/FO", "CSV"], out) == 0 and "".join(out).to_lower().contains('"pcsx2')
	for d in DirAccess.get_directories_at("/proc"):
		if d.is_valid_int() and _is_pcsx2(int(d)):
			return true
	return false


static func _is_pcsx2(pid: int) -> bool:
	var f := FileAccess.open("/proc/%d/stat" % pid, FileAccess.READ)
	var stat := f.get_line() if f else ""
	if stat == "" or GameCloser.is_over(stat):
		return false
	if stat.get_slice("(", 1).to_lower().begins_with("pcsx2"):
		return true
	f = FileAccess.open("/proc/%d/cmdline" % pid, FileAccess.READ)
	var line := GameCloser.split(f.get_buffer(4096)) if f else PackedStringArray()
	return not line.is_empty() and line[0].get_file().to_lower().begins_with("pcsx2")


## Windows lets nobody write to a card that PCSX2 has open.
static func _is_free(path: String) -> bool:
	return not is_running() and (not FileAccess.file_exists(path) or FileAccess.open(path, FileAccess.READ_WRITE) != null)


## PCSX2 can open the cards it uses for the game at `rom`. If somebody else holds one it starts without
## it, and the player would play on with no saves. For a worker, as it waits a
## moment for who lets go.
static func can_play(rom: String) -> bool:
	# First, as each of the other looks would wait for such a file again.
	if not Pcsx2State.can_read_slots():
		return false
	var own := Pcsx2State.own_slots()
	var serial := Ps2Disc.of(rom) if not own.is_empty() else ""
	for path: String in _files(own[serial]) if own.has(serial) else in_use():
		if path != "" and FileAccess.file_exists(path) and SafeFile.patiently(func() -> Variant: return FileAccess.open(path, FileAccess.READ_WRITE)) == null:
			return false
	return true


# ---- putting one in its place


## Everything but the last step. `was`: the word for what the game has there
## now. Gives `[how, { card, old, new }]` for `finish`, and the changed copy lies
## beside the card. `how` is "ok", "inuse", "full", "card_full" when it does not
## fit on the card, or ODD.
static func prepare(path: String, pack: PackedByteArray, was: String) -> Array:
	if is_running():
		return ["inuse", {}]
	var all := open()
	var found := all.find(path)
	if found.why != "":
		return [found.why if found.why in [ODD, UNREAD, AWAY] else "inuse", {}]
	if Ps2Pack.mark(found.pack) != was:
		return ["inuse", {}]
	var c: Card = null
	for one in all.cards:
		if one and (one.path == found.card or (found.card == "" and c == null)):
			c = one
	# A new card of PCSX2 has the usual size; anything else in that place we
	# would not understand.
	if c == null or c.is_folder or (c.image == null and not c.is_new):
		return [ODD, {}]
	var serial := Ps2Disc.of(path)
	var raw := c.raw if c.image else Ps2Image.fresh()
	var changed := Ps2Image.read(raw)
	if changed == null:
		return [ODD, {}]
	if not changed.replace(serial, pack):
		return ["card_full", {}]
	var bytes := changed.bytes()
	if not is_right(raw, bytes, serial, pack):
		return [ODD, {}]
	var part := c.path + SavePlace.PART
	# One that never got its place, while the card had gone on.
	if _read(part).is_unread:
		return [UNREAD, {}]
	if not _put_aside(part, c):
		return ["full", {}]
	if not c.raw.is_empty() and not _keep(c.path, c.raw):
		return ["full", {}]
	var note := {"card": c.path, "old": SaveUnit.md5(c.raw) if not c.is_missing else "", "new": SaveUnit.md5(bytes)}
	# Read again from the drive, not from memory.
	if not SafeFile.write(part, bytes) or FileAccess.get_md5(part) != note.new:
		if FileAccess.file_exists(part):
			DirAccess.remove_absolute(part)
		return ["full", {}]
	return ["ok", note]


## Whether `after` is `before` with nothing else changed than this game's
## folders, and with those being `pack`.
static func is_right(before: PackedByteArray, after: PackedByteArray, serial: String, pack: PackedByteArray) -> bool:
	var a := Ps2Image.read(before)
	var b := Ps2Image.read(after)
	if a == null or b == null or before.size() != after.size() or b.take(serial) != pack or not b.is_sound(serial) or not b.is_sound_around():
		return false
	var others := func(i: Ps2Image) -> Dictionary:
		var out := {}
		for f in i.folders:
			if not Ps2Card.is_of(f.name, serial):
				out[f.name] = i.place_of(f)
		return out
	# Not only the same files, also in the same places and with the same bytes
	# for finding errors.
	return others.call(a) == others.call(b) and a.lost() == b.lost()


## The last step. It can run twice, also after Uchii was ended in the middle.
## False when somebody was at the card meanwhile: then that stays as it is. If
## the changed copy is still there after that, it has to be done again later.
static func finish(note: Dictionary) -> bool:
	var card: String = note.card
	var part := card + SavePlace.PART
	var c := _read(card)
	if c.is_unread:
		return false
	var there := SaveUnit.md5(c.raw) if not c.is_missing else ""
	if there == note.new:
		_drop(part)
		return true
	# Windows takes the old one away before the new one gets its name. If that
	# was all, no card is left, or a new one that PCSX2 made, with nothing on it.
	# Then the changed copy is the only whole one.
	var is_gone: bool = note.old != "" and there != note.old and _is_blank(c)
	var new := _read(part)
	if new.is_missing or new.is_unread:
		return false
	if SaveUnit.md5(new.raw) != note.new or (there != note.old and not is_gone) or not _is_free(card):
		if not is_gone:
			_put_aside(part, c)
		return false
	return _put(part, card)


## No card, or one with no save on it. What the console itself notes there, as
## soon as a game starts, is none.
static func _is_blank(c: Card) -> bool:
	return c.is_new or (c.image != null and c.image.folders.all(func(f: Ps2Image.Folder) -> bool: return f.name.substr(2).begins_with("DATA-SYSTEM")))


## A changed copy that is not needed any more. If it has a save that the card has
## not, the player went on with another card while it was away. Then it is the
## only one with those, and stays in `BEFORE` for good. False when it could not.
static func _put_aside(part: String, c: Card) -> bool:
	var copy := _read(part)
	if copy.is_unread:
		return false
	if copy.image:
		var there := {}
		if c.image:
			for f in c.image.folders:
				there[f.name] = c.image.place_of(f)
		if copy.image.folders.any(func(f: Ps2Image.Folder) -> bool: return there.get(f.name) != copy.image.place_of(f)):
			var dir := BEFORE + "/" + c.path.get_file()
			DirAccess.make_dir_recursive_absolute(dir)
			var n := int(Time.get_unix_time_from_system())
			# Two can come in one second, and none may take the place of another.
			while FileAccess.file_exists("%s/was away %d.ps2" % [dir, n]):
				n += 1
			return SafeFile.move(part, "%s/was away %d.ps2" % [dir, n])
	_drop(part)
	return true


## Puts a card back whose changed copy is all that is left of it, also when
## nothing was noted about that: version 0.8.0 forgot it. All games share the
## card, so this comes before any of them starts or gets a save. False while one
## is still away.
static func mend() -> bool:
	var good := true
	for f in _names(Pcsx2State.cards()):
		var card := Pcsx2State.cards() + "/" + f.trim_suffix(SavePlace.PART)
		if f.ends_with(SavePlace.PART) and _read(card).is_away:
			good = not is_running() and _bring_back(card) and good
		elif f.ends_with(SavePlace.PART) and _read(card + SavePlace.PART).is_unread:
			good = false
	return good


static func _bring_back(card: String) -> bool:
	var part := _read(card + SavePlace.PART)
	if part.image or part.is_unread:
		var good := part.image != null and _put(part.path, card)
		print("the memory card %s was only there as a copy%s" % [card.get_file(), "" if good else ", and still is"])
		return good
	# Damaged. The last whole one from before is the next best.
	var dir := BEFORE + "/" + card.get_file()
	var numbers := _kept(dir)
	while not numbers.is_empty():
		var old := _read("%s/%d.ps2" % [dir, numbers.pop_back()])
		if old.image:
			return SafeFile.write(card, old.raw)
	# Nothing whole is left. It stays, but not in the way of a new card.
	return DirAccess.rename_absolute(part.path, card + ".damaged") == OK


## Windows can refuse the new name while somebody reads the copy. Reading it is
## all we need then.
static func _put(part: String, card: String) -> bool:
	if SafeFile.move(part, card):
		return true
	if FileAccess.file_exists(card) or not FileAccess.file_exists(part):
		return false
	var bytes: Variant = SafeFile.whole(part)
	if bytes == null or not SafeFile.write(card, bytes) or SafeFile.sum(card) != SaveUnit.md5(bytes):
		return false
	_drop(part)
	return true


static func _drop(part: String) -> void:
	if part.ends_with(SavePlace.PART) and FileAccess.file_exists(part):
		DirAccess.remove_absolute(part)


static func is_note(n: Variant) -> bool:
	return n is Dictionary and n.get("card") is String and n.get("old") is String and n.get("new") is String and SaveSnap.is_hash(n.new) \
		and String(n.card).get_base_dir() == Pcsx2State.cards() and not String(n.card).get_file() in ["", ".", ".."]


## Keeps the whole card. False when it could not.
static func _keep(path: String, raw: PackedByteArray) -> bool:
	var dir := BEFORE + "/" + path.get_file()
	var numbers := _kept(dir)
	var md5 := SaveUnit.md5(raw)
	if not numbers.is_empty() and FileAccess.get_md5("%s/%d.ps2" % [dir, numbers[-1]]) == md5:
		return true
	var to := "%s/%d.ps2" % [dir, numbers[-1] + 1 if not numbers.is_empty() else 1]
	if not SafeFile.write(to, raw) or FileAccess.get_md5(to) != md5:
		return false
	numbers = _kept(dir)
	while numbers.size() > MOST:
		var n: int = numbers.pop_front()
		DirAccess.remove_absolute("%s/%d.ps2" % [dir, n])
	return true


## The newest whole card in `BEFORE`, or "".
static func last_kept(card: String) -> String:
	var dir := BEFORE + "/" + card.get_file()
	var numbers := _kept(dir)
	return "%s/%d.ps2" % [dir, numbers[-1]] if not numbers.is_empty() else ""


static func _kept(dir: String) -> Array:
	var out := []
	for f in DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray():
		if f.get_extension() == "ps2" and f.get_basename().is_valid_int():
			out.append(int(f.get_basename()))
	out.sort()
	return out
