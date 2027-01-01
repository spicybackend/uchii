class_name SaveUnit
## What a game itself has saved on this device, and the state that belongs to
## it. Only for games in RetroArch whose save is theirs alone, and for those in
## PCSX2, whose folders are taken off the memory card that all games share, see
## Ps2Saves.

## How the files of a save end after the game's name. RetroArch writes `srm`
## for nearly everything; `rtc` is a clock, which goes on by itself, so it never
## says that something changed.
const ENDS := {
	"nes": ["srm"], "snes": ["srm", "rtc"], "n64": ["srm"], "gb": ["srm", "rtc"], "gbc": ["srm", "rtc"], "gba": ["srm", "rtc"],
	"mastersystem": ["srm"], "megadrive": ["srm"], "sega32x": ["srm"], "gamegear": ["srm"], "psx": ["srm", "1.mcr"],
	"ps2": [PACK],
}
## The folders of a PlayStation 2 game, see Ps2Pack. On a server they are a whole
## card of their own.
const PACK := "psu"
const CARD := "ps2"
const CLOCK := "rtc"
## Why it has to wait: it is there, but cannot be read now.
const UNREAD := "unread"
## Their cores write the same save in different ways.
const PICKY: Array[String] = ["mastersystem", "megadrive", "sega32x", "gamegear"]
## More than any of them has.
const MOST := 16 << 20
const MOST_STATE := 96 << 20
## What Mupen64Plus-Next writes for a game that saved nothing: four empty
## Controller Paks among other things, so it is not blank to look at.
const EMPTY_N64 := "dc7ce62eb63b8f5d8736435e5638e301"
## As much of an MD5 as fits in a name.
const SHORT := 12


## Everything is read in one go, so that what is sent is what was looked at.
## `state` is what the server calls the state that counts, which is its MD5 but
## for PCSX2, and `slot` where it is.
class Here:
	## `{ ending: bytes }` of all files that hold something.
	var files := {}
	## What the save is, in one word. "" when there is none.
	var save := ""
	var state := ""
	var state_file := ""
	## The MD5 of that file itself.
	var state_md5 := ""
	var slot := -1
	## The disc it was made with, for PCSX2.
	var disc := ""
	## When the newest of it was written, by the clock of this device.
	var at := 0
	## The slot of the memory card it is on, for a PlayStation 2.
	var card := 0
	## The name of that card's file.
	var card_file := ""
	## "" or why it has to stay out of this: "card" when a memory card has the
	## saves of other games too, "large", or what Ps2Saves says.
	var why := ""

	func is_empty() -> bool:
		return save == "" and state == ""

	func is_like(o: Here) -> bool:
		return save == o.save and state == o.state


static func stem(path: String) -> String:
	return path.get_file().get_basename()


static func folder(system: String) -> String:
	return "user://saves/%s/saves" % system


static func file_of(system: String, stem_: String, end: String) -> String:
	return "%s/%s.%s" % [folder(system), stem_, end]


## Whether there is a file at all.
static func is_any(system: String, path: String, cards: Ps2Saves = null) -> bool:
	if system == "ps2":
		return not (cards if cards else Ps2Saves.open()).find(path).pack.is_empty()
	return ENDS.get(system, []).any(func(end: String) -> bool: return FileAccess.file_exists(file_of(system, stem(path), end)))


## For a worker. `with_state`: the state counts too, for this `choice`. `cards`:
## when many games of a PlayStation 2 are asked about.
static func read(system: String, path: String, key: String, choice: String, with_state: bool, cards: Ps2Saves = null) -> Here:
	var out := Here.new()
	if system == "ps2":
		_read_cards(out, (cards if cards else Ps2Saves.open()).find(path))
	for end: String in ENDS.get(system, []) if system != "ps2" else []:
		var file := file_of(system, stem(path), end)
		if not FileAccess.file_exists(file):
			continue
		if FileAccess.get_size(file) > MOST:
			out.why = "large"
			continue
		var read_: Variant = SafeFile.whole(file)
		if read_ == null:
			# Never as if there was none: another one would take its place.
			out.why = UNREAD
			continue
		var bytes: PackedByteArray = read_
		if end != CLOCK and is_blank(system, bytes):
			continue
		if system == "psx" and makers(bytes).size() > 1:
			out.why = "card"
		out.files[end] = bytes
		if end != CLOCK:
			out.at = maxi(out.at, FileAccess.get_modified_time(file))
	out.save = mark(out.files)
	if out.save == "":
		# A clock alone is no save.
		out.files = {}
	if with_state:
		var g := _game(system, path, key)
		var one := SaveState.find(choice, g)
		var file: String = one.get("file", "")
		if file != "" and FileAccess.file_exists(file) and FileAccess.get_size(file) <= MOST_STATE:
			out.state_md5 = SafeFile.sum(file)
			if out.state_md5 == "":
				out.why = UNREAD
				return out
			out.state = SaveState.word(choice, file, out.state_md5)
			if out.state == "":
				return out
			out.state_file = file
			out.slot = one.slot
			if choice == Pcsx2State.ID:
				out.disc = Pcsx2State.disc_of(g, out.state_md5)
			out.at = maxi(out.at, FileAccess.get_modified_time(file))
	return out


static func _read_cards(out: Here, found: Ps2Saves.Found) -> void:
	out.why = found.why
	if Ps2Pack.is_blank(found.pack):
		return
	out.files[PACK] = found.pack
	out.card = found.slot
	out.card_file = found.card.get_file()
	# A clock that was set wrong in the console must not say "in two years".
	var at_ := Ps2Pack.at(found.pack)
	out.at = at_ if at_ > 0 and at_ <= Time.get_unix_time_from_system() else FileAccess.get_modified_time(found.card)


static func _game(system: String, path: String, key: String) -> Game:
	var g := Game.new()
	g.store = "rom"
	g.system = system
	g.path = path
	g.id = key.trim_prefix("rom:")
	return g


## One word for the files of a save: the same for the same progress, whatever
## the clock says.
static func mark(files: Dictionary) -> String:
	var ends := files.keys().filter(func(e: String) -> bool: return e != CLOCK)
	ends.sort()
	if ends.is_empty():
		return ""
	if ends == [PACK]:
		return Ps2Pack.mark(files[PACK])
	if ends.size() == 1:
		return md5(files[ends[0]])
	return "\n".join(ends.map(func(e: String) -> String: return e + ":" + md5(files[e]))).md5_text()


static func md5(bytes: PackedByteArray) -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_MD5)
	if not bytes.is_empty():
		h.update(bytes)
	return h.finish().hex_encode()


## A game that was only opened leaves a file with nothing in it. That must
## never count as progress, or it could take the place of a real save.
static func is_blank(system: String, bytes: PackedByteArray) -> bool:
	if bytes.is_empty():
		return true
	if system == "psx" and _is_card(bytes):
		return makers(bytes).is_empty()
	if system == "n64" and md5(bytes) == EMPTY_N64:
		return true
	return bytes[0] in [0, 255] and bytes.count(bytes[0]) == bytes.size()


static func _is_card(bytes: PackedByteArray) -> bool:
	return bytes.size() >= 128 << 10 and bytes[0] == 0x4D and bytes[1] == 0x43


## The codes of the games with something on a PlayStation memory card. Its
## first block says for each of the others whose it is.
static func makers(bytes: PackedByteArray) -> Array:
	var out := {}
	if _is_card(bytes):
		for i in range(1, 16):
			if bytes[i * 128] == 0x51:
				out[bytes.slice(i * 128 + 12, i * 128 + 22).get_string_from_ascii()] = true
	return out.keys()


# ---- as RomM stores it


## `[name, bytes, hash, shape]` for sending, or empty when it could not be
## packed. One file goes as it is, more as a zip.
static func pack(files: Dictionary, name_: String, aside: String) -> Array:
	var ends := files.keys()
	ends.sort()
	if ends == [PACK]:
		var card := Ps2Pack.to_card(files[PACK])
		return ["%s%s.%s" % [safe(name_), tag(mark(files)), CARD], card, md5(card), "SINGLE"] if not card.is_empty() else []
	if ends.size() == 1:
		return ["%s.%s" % [safe(name_), ends[0]], files[ends[0]], md5(files[ends[0]]), "SINGLE"]
	DirAccess.make_dir_recursive_absolute(aside.get_base_dir())
	var z := ZIPPacker.new()
	if z.open(aside) != OK:
		return []
	# The names in it are the same on every device, whatever the game is
	# called there: they are a part of the hash.
	for end: String in ends:
		z.start_file("save." + end)
		z.write_file(files[end])
		z.close_file()
	z.close()
	var bytes := FileAccess.get_file_as_bytes(aside)
	DirAccess.remove_absolute(aside)
	return ["%s%s.zip" % [safe(name_), tag(mark(files))], bytes, hash_of_several(files, "save."), "MULTI"] if not bytes.is_empty() else []


## RomM's hash of a zip is made of its names and what is in each.
static func hash_of_several(files: Dictionary, before := "") -> String:
	var names := files.keys().map(func(e: String) -> String: return before + e)
	names.sort()
	return "\n".join(names.map(func(n: String) -> String: return n + ":" + md5(files[n.trim_prefix(before)]))).md5_text()


## `{ ending: bytes }` of a save from the server, or empty when it is not one
## for `system`. Its names are only used for how they end. `serial`: the number
## of the disc, for a PlayStation 2.
static func unpack(file: String, name_: String, shape: String, hash_: String, system: String, serial := "") -> Dictionary:
	var out := {}
	if system == "ps2":
		var raw := FileAccess.get_file_as_bytes(file)
		var pack_: Variant = Ps2Pack.from_card(raw, serial) if md5(raw) == hash_ else null
		return {PACK: pack_} if pack_ != null and not Ps2Pack.is_blank(pack_) else {}
	if shape == "SINGLE":
		var bytes := FileAccess.get_file_as_bytes(file)
		var end := end_of(name_, system)
		return {end: bytes} if end not in ["", CLOCK] and md5(bytes) == hash_ and not is_blank(system, bytes) else {}
	if expands_to(FileAccess.get_file_as_bytes(file)) > MOST:
		return {}
	var z := ZIPReader.new()
	if z.open(file) != OK:
		return {}
	var named := {}
	for one in z.get_files():
		var end := end_of(one, system)
		if end == "" or out.has(end) or one.contains("/") or one.contains("\\"):
			out = {}
			break
		out[end] = z.read_file(one)
		named[one] = out[end]
	z.close()
	return out if not out.is_empty() and hash_of_several(named) == hash_ and mark(out) != "" else {}


## What a zip says it holds, all together. One of a few KB can hold more than
## this device has memory.
static func expands_to(bytes: PackedByteArray) -> int:
	var all := 0
	var at := bytes.size() - 22
	while at >= 0 and at > bytes.size() - 1000 and bytes.decode_u32(at) != 0x06054b50:
		at -= 1
	if at < 0 or bytes.decode_u32(at) != 0x06054b50:
		return MOST + 1
	var count := bytes.decode_u16(at + 10)
	at = bytes.decode_u32(at + 16)
	if count > 8:
		return MOST + 1
	for i in count:
		if at + 46 > bytes.size() or bytes.decode_u32(at) != 0x02014b50:
			return MOST + 1
		all += bytes.decode_u32(at + 24)
		at += 46 + bytes.decode_u16(at + 28) + bytes.decode_u16(at + 30) + bytes.decode_u16(at + 32)
	return all


## The ending of a name if it is one of `system`, else "".
static func end_of(name_: String, system: String) -> String:
	var best := ""
	for end: String in ENDS.get(system, []):
		if name_.to_lower().ends_with("." + end) and end.length() > best.length():
			best = end
	return best


## Says in a name which save something belongs to.
static func tag(mark_: String) -> String:
	return " (save %s)" % (mark_.left(SHORT) if mark_ != "" else "none")


## What `tag` said, "none", or "" when it is not one of ours.
static func tagged(name_: String) -> String:
	var m := RegEx.create_from_string(" \\(save ([0-9a-f]{%d}|none)\\)" % SHORT).search(name_)
	return m.get_string(1) if m else ""


## A name that is good on every server.
static func safe(name_: String) -> String:
	var out := RegEx.create_from_string("[\\x00-\\x1f\\x7f/\\\\:*?\"<>|;%]").sub(name_, "_", true).left(80).strip_edges().lstrip(".")
	return out if out != "" else "save"
