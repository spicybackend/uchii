class_name SteamShelf
## How Uchii itself looks in Steam: gives its shortcut there a cover, banner
## and logo. These picture files are all it ever writes in Steam's folder, and
## it leaves alone what the player chose. Steam shows them after a restart.

## Our file and what Steam calls it, after the number of the shortcut.
const PICTURES := {"cover": "p", "wide": "", "hero": "_hero", "logo": "_logo"}
## What was put where, as `sha256sum` writes it; uninstall.sh reads it too.
const NOTES := "user://steam_art.txt"


## Returns how many pictures were written.
static func dress(roots: Array[String] = SteamLibrary.roots(), exe := OS.get_executable_path(), notes := NOTES) -> int:
	var ours := _read_notes(notes)
	var done := {}
	var written := 0
	for root in roots:
		var users := root + "/userdata"
		for user in DirAccess.get_directories_at(users) if DirAccess.dir_exists_absolute(users) else PackedStringArray():
			var config := "%s/%s/config" % [users, user]
			for id in shortcuts(FileAccess.get_file_as_bytes(config + "/shortcuts.vdf"), exe):
				for picture: String in PICTURES:
					# One Steam folder can be found by several names.
					var place := "%s/%s%s" % [user, id, PICTURES[picture]]
					if done.has(place):
						continue
					done[place] = true
					if _put(picture, "%s/grid/%s%s" % [config, id, PICTURES[picture]], ours):
						written += 1
	if written > 0:
		var f := FileAccess.open(notes, FileAccess.WRITE)
		if f:
			for path: String in ours:
				f.store_line("%s  %s" % [ours[path], path])
		print("steam: %d pictures for our shortcut" % written)
	return written


static func _put(picture: String, stem: String, ours: Dictionary) -> bool:
	var path := stem + ".png"
	var data := FileAccess.get_file_as_bytes("res://steam/%s.png" % picture)
	if data.is_empty():
		return false
	var sum := _sum(data)
	if FileAccess.file_exists(path):
		var now := _sum(FileAccess.get_file_as_bytes(path))
		if now == sum or now != ours.get(path, ""):
			return false
	elif ours.has(path):
		# The player took ours away.
		return false
	for ext: String in [".jpg", ".jpeg", ".webp"]:
		if FileAccess.file_exists(stem + ext):
			return false
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null or not f.store_buffer(data):
		return false
	ours[path] = sum
	return true


static func _sum(data: PackedByteArray) -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(data)
	return h.finish().hex_encode()


static func _read_notes(file: String) -> Dictionary:
	var out := {}
	for line in FileAccess.get_file_as_string(file).split("\n", false) if FileAccess.file_exists(file) else PackedStringArray():
		if line.length() > 66:
			out[line.substr(66)] = line.left(64)
	return out


## The numbers of the shortcuts in a shortcuts.vdf that start `exe`.
static func shortcuts(data: PackedByteArray, exe: String) -> Array[String]:
	var out: Array[String] = []
	var all: Variant = _block(data, [0], 0).get("shortcuts")
	if all is Dictionary:
		for s: Variant in all.values():
			if s is Dictionary and s.get("appid") is int and s.get("exe") is String and _same(s.exe, exe):
				out.append(str(s.appid))
	return out


static func _same(a: String, b: String) -> bool:
	var plain := func(p: String) -> String:
		p = p.strip_edges().trim_prefix("\"").trim_suffix("\"").replace("\\", "/")
		# Bazzite and other Fedora Atomic systems: one folder, two names.
		p = p.trim_prefix("/var") if p.begins_with("/var/home/") else p
		return p.to_lower() if OS.get_name() == "Windows" else p
	return plain.call(a) == plain.call(b)


## Reads one block of Steam's binary format; `at` holds the position. Stops
## quietly at the end of a file that was cut short.
static func _block(data: PackedByteArray, at: Array, depth: int) -> Dictionary:
	var out := {}
	while at[0] < data.size() and depth < 8:
		var kind := data[at[0]]
		at[0] += 1
		if kind == 8:
			break
		var key := _text(data, at).to_lower()
		match kind:
			0: out[key] = _block(data, at, depth + 1)
			1: out[key] = _text(data, at)
			2:
				if at[0] + 4 > data.size():
					at[0] = data.size()
				else:
					out[key] = data.decode_u32(at[0])
					at[0] += 4
			_: at[0] = data.size()
	return out


static func _text(data: PackedByteArray, at: Array) -> String:
	var end := data.find(0, at[0])
	if end < 0:
		end = data.size()
	var t := data.slice(at[0], end).get_string_from_utf8()
	at[0] = end + 1
	return t
