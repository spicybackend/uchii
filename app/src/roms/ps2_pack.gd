class_name Ps2Pack
## The folders one game has on a memory card, in one piece. Here they stand one
## after the other as in a `.psu` file, which other tools for memory cards know:
## the folder's entry, two for itself and its parent, then each file with its
## entry first and filled up to whole kilobytes.
##
## On a RomM server the same is a whole memory card of 8 MB with nothing else on
## it. That is what RomM and its app Argosy exchange, so saves can be shared with
## them.

const ENTRY := 512
const STEP := 1024
## No card that we know has more in it.
const MOST_FILES := 1000


## `folders`: `{ entry, self, parent, files: [[entry, content]] }` each. Where
## they were on a card is left out, and they are put in order.
static func write(folders: Array) -> PackedByteArray:
	folders.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _raw_name(a.entry).hex_encode() < _raw_name(b.entry).hex_encode())
	var out := PackedByteArray()
	for f: Dictionary in folders:
		out.append_array(Ps2Image._placed(f.entry, 0, f.files.size() + 2))
		out.append_array(Ps2Image._placed(f.self, 0))
		out.append_array(Ps2Image._placed(f.parent, 0))
		for file: Array in f.files:
			out.append_array(Ps2Image._placed(file[0], 0))
			out.append_array(file[1])
			if file[1].size() % STEP:
				out.append_array(Ps2Image._blank(STEP - file[1].size() % STEP))
	return out


## The other way round, or null when it is not whole.
static func read(pack: PackedByteArray) -> Variant:
	var out := []
	var at := 0
	while at < pack.size():
		if at + ENTRY * 3 > pack.size():
			return null
		var f := {"entry": pack.slice(at, at + ENTRY), "self": pack.slice(at + ENTRY, at + ENTRY * 2), "parent": pack.slice(at + ENTRY * 2, at + ENTRY * 3), "files": []}
		var mode: int = f.entry.decode_u16(0)
		var count: int = f.entry.decode_u32(4)
		if not mode & Ps2Card.IS_THERE or not mode & Ps2Card.IS_FOLDER or count < 2 or count > MOST_FILES:
			return null
		at += ENTRY * 3
		for i in count - 2:
			if at + ENTRY > pack.size():
				return null
			var e := pack.slice(at, at + ENTRY)
			var long := e.decode_u32(4)
			at += ENTRY
			if not e.decode_u16(0) & Ps2Image.IS_FILE or at + long > pack.size():
				return null
			f.files.append([e, pack.slice(at, at + long)])
			at += ceili(float(long) / STEP) * STEP
		out.append(f)
	return out if at == pack.size() else null


static func _raw_name(entry: PackedByteArray) -> PackedByteArray:
	return entry.slice(0x40, 0x60)


## One word for what the game has saved: the names and contents of its files. Not
## the times on the card, nor where on it they lie, so it is the same on every
## device until the game saves something else. RomM's library for this, argosy-sigil,
## comes to the same word. The server itself only knows the MD5 of the whole card,
## so ours goes into the file's name.
static func mark(pack: PackedByteArray) -> String:
	var folders: Variant = read(pack)
	if is_blank(pack):
		return ""
	var lines := []
	for f: Dictionary in folders:
		var h := Ps2Card._hash()
		h.update(_raw_name(f.entry))
		for file: Array in f.files:
			h.update(_raw_name(file[0]))
			h.update(file[0].slice(4, 8))
			if not file[1].is_empty():
				h.update(file[1])
		lines.append(Ps2Card._name(f.entry) + ":" + h.finish().hex_encode())
	return "\n".join(lines).md5_text()


## Folders without anything in them are no progress.
static func is_blank(pack: PackedByteArray) -> bool:
	var folders: Variant = read(pack)
	return folders == null or folders.all(func(f: Dictionary) -> bool: return f.files.all(func(file: Array) -> bool: return file[1].is_empty()))


## How much is in it.
static func size(pack: PackedByteArray) -> int:
	var out := 0
	var folders: Variant = read(pack)
	for f: Dictionary in folders if folders != null else []:
		for file: Array in f.files:
			out += file[1].size()
	return out


## When something in it was last written, in Unix time, or 0. The console's clock
## runs on Japanese time, and PCSX2 sets it so.
static func at(pack: PackedByteArray) -> int:
	var out := 0
	var folders: Variant = read(pack)
	for f: Dictionary in folders if folders != null else []:
		for e: PackedByteArray in [f.entry] + f.files.map(func(file: Array) -> PackedByteArray: return file[0]):
			var year := e.decode_u16(0x1E)
			if year > 2000 and year < 2100 and e[0x1D] in range(1, 13) and e[0x1C] in range(1, 32) and e[0x1B] < 24 and e[0x1A] < 60 and e[0x19] < 60:
				out = maxi(out, int(Time.get_unix_time_from_datetime_dict({"year": year, "month": e[0x1D], "day": e[0x1C], "hour": e[0x1B], "minute": e[0x1A], "second": e[0x19]})) - 9 * 3600)
	return out


# ---- as RomM stores it


## A card with only this on it, or empty when it does not fit on one.
static func to_card(pack: PackedByteArray) -> PackedByteArray:
	var image := Ps2Image.read(Ps2Image.fresh())
	if image == null or not image.replace("", pack):
		return PackedByteArray()
	# Here the same save has to give the same bytes each time.
	image._new.erase(Ps2Image.SUM_PAGE)
	return image.bytes()


## What the game with this number has on a card from a server, or null when that
## is no card we can read to the last byte.
static func from_card(raw: PackedByteArray, serial: String) -> Variant:
	var image := Ps2Image.read(raw) if raw.size() == Ps2Image.NEW_SIZE else null
	return image.take(serial) if image and image.is_sound(serial) else null
