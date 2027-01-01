class_name Ps2Card
## Looks into the memory cards of a PlayStation 2, only to tell whether a game
## has saved since. All games share the same two cards, so a change of the file
## says little: this gives one mark for each folder on them, and a game has
## folders of its own. Nothing is ever written here: Ps2Image makes changed cards.
##
## How a card is laid out follows Ross Ridge's "PlayStation 2 Memory Card File
## System", as mymc and PCSX2 do.

const MAGIC := "Sony PS2 Memory Card Format "
## What a page holds, and how far apart pages are in a file that also has the
## bytes for finding errors, which is the usual one.
const PAGE := 512
const WITH_CHECK := 528
const IS_THERE := 0x8000
const IS_FOLDER := 0x20
## The end of a chain, and what is set in every link of one.
const LAST := 0xFFFFFFFF
const IN_USE := 0x80000000
## Folders in folders do not exist on real cards. This is only a guard.
const DEEPEST := 4

var _file: FileAccess
var _apart := PAGE
## In pages, and in clusters.
var _wide := 2
var _all := 0
var _first := 0
var _root := 0
var _links: PackedByteArray
var _bad := false
## Tables that were read, by cluster.
var _tables := {}


## `{ card: { folder: mark } }` of all cards in `dir`. A card that cannot be
## read has null instead: then nobody knows what is on it.
static func marks(dir: String) -> Dictionary:
	var out := {}
	for f in DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray():
		if f.get_extension().to_lower() in ["ps2", "mc2", "bin"]:
			out[f] = of_file(dir + "/" + f)
	# PCSX2 can also keep a card as a folder.
	for d in DirAccess.get_directories_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray():
		out[d] = of_folder(dir + "/" + d)
	return out


static func of_folder(dir: String) -> Dictionary:
	var out := {}
	for d in DirAccess.get_directories_at(dir):
		var h := _hash()
		_add_files(h, dir + "/" + d, 0)
		out[d] = h.finish().hex_encode()
	return out


static func _add_files(h: HashingContext, dir: String, deep: int) -> void:
	for f in DirAccess.get_files_at(dir):
		# PCSX2's own notes, which it writes anew.
		if not f.begins_with("_pcsx2"):
			h.update(("%s %s\n" % [f, FileAccess.get_md5(dir + "/" + f)]).to_utf8_buffer())
	for d in DirAccess.get_directories_at(dir) if deep < DEEPEST else PackedStringArray():
		h.update((d + "/\n").to_utf8_buffer())
		_add_files(h, dir + "/" + d, deep + 1)


static func _hash() -> HashingContext:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_MD5)
	return h


## `{ folder: mark }`, or null.
static func of_file(path: String) -> Variant:
	return Ps2Card.new()._read(path)


func _read(path: String) -> Variant:
	_file = SafeFile.opened(path)
	if _file == null or _file.get_length() < PAGE:
		return null
	var head := _file.get_buffer(PAGE)
	if head.slice(0, MAGIC.length()) != MAGIC.to_ascii_buffer():
		# A new card has nothing in it but this, until a game prepares it.
		return {} if head.count(0xFF) == PAGE else null
	_wide = head.decode_u16(0x2A)
	_all = head.decode_u32(0x30)
	_first = head.decode_u32(0x34)
	_root = head.decode_u32(0x3C)
	_links = head.slice(0x50, 0x50 + 32 * 4)
	if head.decode_u16(0x28) != PAGE or _wide != 2 or _all == 0 or _all > 1 << 20:
		return null
	if _file.get_length() == _all * _wide * WITH_CHECK:
		_apart = WITH_CHECK
	elif _file.get_length() != _all * _wide * PAGE:
		return null
	var out := {}
	for e: PackedByteArray in _entries(_root, -1):
		if e.decode_u16(0) & IS_FOLDER and _name(e) not in [".", ".."]:
			var h := _hash()
			h.update(_said(e))
			_add(h, e, 0)
			out[_name(e)] = h.finish().hex_encode()
	return null if _bad else out


static func _name(entry: PackedByteArray) -> String:
	# The names on a card can hold any bytes. They are only compared.
	var raw := entry.slice(0x40, 0x60)
	var end := raw.find(0)
	raw = raw.slice(0, end) if end >= 0 else raw
	return raw.get_string_from_ascii() if Array(raw).all(func(b: int) -> bool: return b >= 32 and b < 127) else raw.hex_encode()


## What an entry says about a file, without where on the card it lies.
static func _said(entry: PackedByteArray) -> PackedByteArray:
	return entry.slice(0, 0x10) + entry.slice(0x18)


func _add(h: HashingContext, entry: PackedByteArray, deep: int) -> void:
	var long := entry.decode_u32(4)
	if entry.decode_u16(0) & IS_FOLDER:
		for e: PackedByteArray in _entries(entry.decode_u32(0x10), long):
			h.update(_said(e))
			if _name(e) not in [".", ".."] and deep < DEEPEST:
				_add(h, e, deep + 1)
	elif long > 0:
		var size := _wide * PAGE
		for c: int in _chain(entry.decode_u32(0x10), ceili(float(long) / size)):
			h.update(_cluster(_first + c))


## What is in a folder. `count` is how many places it has, and the first one of
## the top folder says that about itself.
func _entries(at: int, count: int) -> Array:
	var out := []
	var most := count
	for c: int in _chain(at, ceili(count / 2.0) if count >= 0 else -1):
		var data := _cluster(_first + c)
		for i in data.size() / PAGE:
			var e := data.slice(i * PAGE, (i + 1) * PAGE)
			if most < 0:
				most = e.decode_u32(4)
			if most == 0:
				return out
			most -= 1
			if e.decode_u16(0) & IS_THERE:
				out.append(e)
		if most == 0:
			return out
	_bad = _bad or most > 0
	return out


## The clusters that belong together, `need` of them or all there are.
func _chain(at: int, need: int) -> Array:
	var out := []
	while at < _all and not _bad and (need < 0 or out.size() < need):
		out.append(at)
		if out.size() > _all:
			_bad = true
		var next := _next(at)
		if next == LAST:
			return out
		if not next & IN_USE:
			_bad = true
			return out
		at = next & 0x7FFFFFFF
	_bad = _bad or at >= _all
	return out


@warning_ignore("integer_division")
func _next(cluster: int) -> int:
	var many := _wide * PAGE / 4
	var table := cluster / many
	var middle := _links.decode_u32(table / many * 4) if table / many < 32 else LAST
	if middle >= _all:
		_bad = true
		return LAST
	var at := _table(middle).decode_u32(table % many * 4)
	if at >= _all:
		_bad = true
		return LAST
	return _table(at).decode_u32(cluster % many * 4)


func _table(cluster: int) -> PackedByteArray:
	if not _tables.has(cluster):
		_tables[cluster] = _cluster(cluster)
	return _tables[cluster]


func _cluster(n: int) -> PackedByteArray:
	var out := PackedByteArray()
	for i in _wide:
		_file.seek((n * _wide + i) * _apart)
		out.append_array(_file.get_buffer(PAGE))
	if out.size() != _wide * PAGE:
		_bad = true
		out.resize(_wide * PAGE)
	return out


# ---- whose a folder is


## The folders that differ between two of `marks`, by name. Null when one of
## them says nothing about a card.
static func changed(a: Dictionary, b: Dictionary) -> Variant:
	var out: Array[String] = []
	for card: String in _both(a, b):
		var x: Variant = a.get(card, {})
		var y: Variant = b.get(card, {})
		if not (x is Dictionary and y is Dictionary):
			return null
		for folder: String in _both(x, y):
			if x.get(folder) != y.get(folder) and folder not in out:
				out.append(folder)
	return out


## `{ card: [folder] }` of those in `a` that are not in `b` any more. Nothing
## about a card that one of them cannot tell about.
static func gone(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := {}
	for card: String in a:
		var y: Variant = b.get(card)
		if a[card] is Dictionary and y is Dictionary:
			out[card] = a[card].keys().filter(func(f: String) -> bool: return not y.has(f))
	return out


static func _both(a: Dictionary, b: Dictionary) -> Array:
	return a.keys() + b.keys().filter(func(k: String) -> bool: return not a.has(k))


## Whether a folder is surely of the game with this number. Only then may Uchii
## take it to another device.
static func is_of(folder: String, serial: String) -> bool:
	return serial != "" and _number(folder) == serial.replace("-", "").to_upper()


## The number in a folder's name, "SLES12345", or "".
static func _number(folder: String) -> String:
	var m := RegEx.create_from_string("^B[A-Z]([A-Z]{4})-?([0-9]{5})").search(folder)
	return m.get_string(1) + m.get_string(2) if m else ""


## Whether a folder is surely not of the game with this number, "SLES-12345".
## Games name theirs after a number, with two letters for the region before it.
## The console's own one holds its settings and what was played.
static func is_of_another(folder: String, serial: String) -> bool:
	if _number(folder) == "":
		return folder.ends_with("DATA-SYSTEM")
	return serial != "" and not is_of(folder, serial)
