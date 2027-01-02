class_name Bios
## Finds BIOS files by their checksum, whatever they are called and wherever
## they are in the folders given. It only reads them.

const LIST := "res://roms/bios.tsv"
const SEEN := "user://bios_seen.json"
const DEEPEST := 6

## What each system needs: "must" has no game without one, "some" a few games.
## `any`: one file of these is enough; all of the list when it is empty.
## `regions`: the file for the games of each part of the world.
const NEEDS := {
	"ps2": {"level": "must", "any": []},
	"segacd": {"level": "must", "regions": {"Japan": ["bios_CD_J.bin"], "America": ["bios_CD_U.bin"], "Europe": ["bios_CD_E.bin"]}},
	"saturn": {"level": "some", "regions": {"Japan": ["sega_101.bin"], "America and Europe": ["mpr-17933.bin"]}},
	"psx": {"level": "some", "any": []},
	"dreamcast": {"level": "some", "any": ["dc/dc_boot.bin"]},
	"neogeo": {"level": "some", "any": []},
}


class Entry:
	var system := ""
	## The name an emulator looks for, some with a folder before it.
	var name := ""
	var size := 0
	var md5 := ""


static func list(file := LIST) -> Array[Entry]:
	var out: Array[Entry] = []
	for line in FileAccess.get_file_as_string(file).split("\n", false):
		var p := line.split("\t")
		if line.begins_with("#") or p.size() != 4:
			continue
		var e := Entry.new()
		e.system = p[0]
		e.name = p[1]
		e.size = int(p[2])
		e.md5 = p[3].strip_edges()
		out.append(e)
	return out


## `{ md5: path }` of the known files in these folders. Only files with the
## size of a known one are read, and only once while they do not change.
static func find(folders: Array[String], known: Array[Entry], seen_file := SEEN, left_out := {}) -> Dictionary:
	var sizes := {}
	var sums := {}
	for e in known:
		sizes[e.size] = true
		sums[e.md5] = true
	var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(seen_file)) if FileAccess.file_exists(seen_file) else null
	var seen: Dictionary = j if j is Dictionary else {}
	var now := {}
	var out := {}
	var visited := {}
	var mine := RomPlaces.keys_of(folders)
	for folder in folders:
		_look(folder, sizes, sums, seen, now, out, visited, 0, left_out, mine)
	if now != seen:
		var f := FileAccess.open(seen_file, FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(now))
	return out


static func _look(folder: String, sizes: Dictionary, sums: Dictionary, seen: Dictionary, now: Dictionary, out: Dictionary, visited: Dictionary, depth: int, left_out: Dictionary, mine: Dictionary) -> void:
	var where := RomPlaces.real(folder)
	if visited.has(where) or depth > DEEPEST or RomPlaces.is_out(RomPlaces.key_of(where), left_out, mine) or not DirAccess.dir_exists_absolute(folder):
		return
	visited[where] = true
	for name in DirAccess.get_files_at(folder):
		var path := folder.path_join(name)
		var size := FileAccess.get_size(path)
		if not sizes.has(size):
			continue
		var stamp := "%d %d" % [size, FileAccess.get_modified_time(path)]
		var was: Variant = seen.get(path)
		var md5: String = was[1] if was is Array and was.size() == 2 and was[0] == stamp else FileAccess.get_md5(path)
		now[path] = [stamp, md5]
		if sums.has(md5) and not out.has(md5):
			out[md5] = path
	for name in DirAccess.get_directories_at(folder):
		if not name.begins_with("."):
			_look(folder.path_join(name), sizes, sums, seen, now, out, visited, depth + 1, left_out, mine)


## `[level, text]` for a system: "ready", "some" when only a few games miss
## one, or "missing". Null when its games never need a BIOS.
static func status(system: String, known: Array[Entry], found: Dictionary) -> Variant:
	if not NEEDS.has(system):
		return null
	var need: Dictionary = NEEDS[system]
	var here := {}
	for e in known:
		if e.system == system and found.has(e.md5):
			here[e.name] = true
	if need.has("regions"):
		var have: Array[String] = []
		var miss: Array[String] = []
		for region: String in need.regions:
			(have if need.regions[region].any(func(n: String) -> bool: return here.has(n)) else miss).append(region)
		if miss.is_empty():
			return ["ready", "BIOS found"]
		if not have.is_empty():
			return ["some", "No BIOS yet for games from " + " and ".join(miss)]
	elif need.any.is_empty() and not here.is_empty() or need.any.any(func(n: String) -> bool: return here.has(n)):
		return ["ready", "BIOS found"]
	return ["missing", "Needs a BIOS file"] if need.level == "must" else ["some", "Some games need a BIOS file"]


static func can_start(system: String, known: Array[Entry], found: Dictionary) -> bool:
	var s: Variant = status(system, known, found)
	return s == null or s[0] != "missing"


## The BIOS for one PS2 game: of the part of the world its file name tells, as
## some games take their language from it, and of those the newest. The first
## ones from Japan have faults that games stumble over. The names on the list
## are like ps2-0200e-20040614.bin: version, region, `d` for developers, date.
static func for_ps2(game: String, known: Array[Entry], found: Dictionary) -> String:
	var region := ""
	for pair: Array in [["(USA", "a"], ["(Europe", "e"], ["(Australia", "e"], ["(Japan", "j"], ["(World", "a"]]:
		if region == "" and game.containsn(pair[0]):
			region = pair[1]
	var best := ""
	var most := -1
	for e in known:
		if e.system != "ps2" or not found.has(e.md5):
			continue
		var points := int(e.name.substr(4, 4))
		if e.name.substr(8, 1) == region:
			points += 100000
		if e.name.substr(9, 1) != "d":
			points += 10000
		if points > most:
			most = points
			best = e.name
	return best


## Makes `folder` hold the found files of these systems under the names an
## emulator looks for, as links. The player's own files stay as they are.
static func link(systems: Array, known: Array[Entry], found: Dictionary, folder: String) -> int:
	var made := 0
	for e in known:
		if e.system not in systems:
			continue
		var at := folder.path_join(e.name)
		DirAccess.make_dir_recursive_absolute(at.get_base_dir())
		var dir := DirAccess.open(at.get_base_dir())
		if dir == null:
			continue
		var to: String = found.get(e.md5, "")
		if dir.is_link(at):
			if dir.read_link(at) == to:
				made += 1
				continue
			dir.remove(at)
		# A real file here was put there by an emulator: leave it.
		if to != "" and not dir.file_exists(at):
			var err := dir.copy(to, at) if OS.get_name() == "Windows" else dir.create_link(to, at)
			made += 1 if err == OK else 0
	return made
