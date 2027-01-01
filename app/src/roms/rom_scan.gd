class_name RomScan
extends RefCounted
## Finds the games in folders with ROMs, tidy or not. The system of a file
## comes from, in this order: the name of a folder above it, a type only one
## system has, a look inside, and what the player answered for its folder.
## It only reads.

const SEEN := "user://roms_seen.json"
const NOTHING := "none"
const DEEPEST := 8
## Folders with other things than games, also inside a folder with games.
const SKIP: Array[String] = ["media", "downloaded_media", "images", "videos", "manuals", "saves", "states", "screenshots", "cheats", "textures", "bios",
	"update", "updates", "dlc", "mlc01", "dev_hdd0", "system volume information", "$recycle.bin", "lost+found"]

var games: Array[Game] = []
## Folders whose files could be of several systems: `{ path: [file names] }`.
var unclear := {}
## The same for folders the player said a system for: `{ answer's folder: [file
## names] }`. So the answer can be changed later.
var answered := {}
## `{ folder: when it changed last }` for every folder that was read.
var folders := {}

## `{ folder: system or NOTHING }`, as the player answered.
var _answers := {}
## What a look inside said before: `{ path: [changed, system] }`.
var _seen := {}
var _looked := false
var _visited := {}
## Folders the player took out, see RomPlaces.left_out. They stay out below one
## that is looked through. One in the list itself was added again.
var _out := {}
var _ids := {}
var _root := ""


static func scan(folders: Array[String], answers := {}, seen_file := SEEN, out := {}) -> RomScan:
	var s := RomScan.new()
	s._out = out
	for path: Variant in answers:
		if path is String and (answers[path] == NOTHING or RomSystems.ALL.has(answers[path])):
			s._answers[RomPlaces.real(path)] = answers[path]
	if FileAccess.file_exists(seen_file):
		var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(seen_file))
		s._seen = j if j is Dictionary else {}
	for folder in folders:
		if DirAccess.dir_exists_absolute(folder):
			s._root = folder
			s._folder(folder, _named_above(folder), 0)
	s._gather_unclear()
	RomNames.tell_apart(s.games)
	if s._looked:
		var f := FileAccess.open(seen_file, FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(s._seen))
	return s


## A folder the player picked may be inside one named after the system.
static func _named_above(folder: String) -> String:
	var above := folder.get_base_dir()
	return RomSystems.by_folder(above.get_file()) if above != RomPlaces.home() else ""


func _folder(path: String, system: String, depth: int) -> void:
	var where := RomPlaces.real(path)
	if _visited.has(where) or depth > DEEPEST or (depth > 0 and _out.has(RomPlaces.key_of(where))):
		return
	_visited[where] = true
	# Before it is read, so that what comes meanwhile is not missed.
	folders[where] = int(FileAccess.get_modified_time(where))
	var named := RomSystems.by_folder(path.get_file())
	system = named if named != "" else system
	var inside := DirAccess.get_directories_at(path)
	if _is_whole_game(path, inside, system):
		return
	var files: Array[String] = []
	for name in DirAccess.get_files_at(path):
		if not name.begins_with("."):
			files.append(path.path_join(name))
	files = RomFiles.without_parts(files)
	for file in files:
		_file(file, system, where)
	for name in inside:
		if not name.begins_with(".") and name.to_lower() not in SKIP:
			_folder(path.path_join(name), system, depth + 1)


## Wii U and PS3 games can be a folder with everything loose inside.
func _is_whole_game(path: String, inside: PackedStringArray, system: String) -> bool:
	if "code" in inside and ("content" in inside or "meta" in inside):
		for name in DirAccess.get_files_at(path + "/code"):
			if name.get_extension().to_lower() == "rpx":
				_add(path + "/code/" + name, "wiiu", RomNames.clean(path.get_file()))
				return true
	if "PS3_GAME" in inside:
		_add(path, "ps3", RomNames.clean(path.get_file().trim_suffix(".ps3")))
		return true
	return system == "" and RomNames.is_extra(path.get_file())


func _file(file: String, system: String, folder: String) -> void:
	var ext := file.get_extension().to_lower()
	var stem := file.get_file().get_basename()
	if RomNames.is_extra(stem):
		return
	if system == "" or not RomSystems.takes(system, ext):
		system = RomSystems.by_type(ext)
	if system == "":
		if ext not in RomSystems.SHARED:
			return
		system = _look_inside(file, ext)
		if system == "?":
			var from := _answered_at(folder)
			system = _answers.get(from, "")
			if system != "":
				if not answered.has(from):
					answered[from] = []
				answered[from].append(file.get_file())
			else:
				if not unclear.has(folder):
					unclear[folder] = []
				unclear[folder].append(file.get_file())
				return
		if system in ["", NOTHING] or not RomSystems.takes(system, ext):
			return
	var title := ""
	if RomSystems.is_arcade(system) and ext != "neo":
		var known: Variant = RomNames.arcade(stem)
		if known == "":
			return
		title = RomNames.clean(known) if known != null else stem
	if title == "":
		title = RomNames.title_of(file, _own_folder(file))
	_add(file, system, title)


## The name of the folder around a file, when that can be the game's name.
func _own_folder(file: String) -> String:
	var dir := file.get_base_dir()
	return "" if dir == _root or RomSystems.by_folder(dir.get_file()) != "" else dir.get_file()


## The system, "?" when only the player knows, or "" for something else.
func _look_inside(file: String, ext: String) -> String:
	var changed := int(FileAccess.get_modified_time(file))
	var was: Variant = _seen.get(file)
	if was is Array and was.size() == 2 and int(was[0]) == changed:
		return was[1]
	var system := RomSniff.system_of(file)
	if system == "":
		# A zip with nothing we know in it is only a game in an arcade's list.
		system = "?" if ext != "zip" or RomNames.arcade(file.get_file().get_basename()) else ""
	_seen[file] = [changed, system]
	_looked = true
	return system


## This folder or the nearest one above it that has an answer, or "".
func _answered_at(folder: String) -> String:
	var at := folder
	while at != "/" and at != "" and not _answers.is_empty():
		if _answers.has(at):
			return at
		var up := at.get_base_dir()
		if up == at:
			break
		at = up
	return ""


func _add(path: String, system: String, title: String) -> void:
	var g := Game.new()
	g.store = "rom"
	g.system = system
	g.path = path
	g.title = title
	# By name, not by path: the same card can turn up somewhere else.
	g.id = system + "-" + (title + "/" + path.get_file()).to_lower().md5_text().left(16)
	if _ids.has(g.id):
		return
	_ids[g.id] = true
	games.append(g)


## The same for two looks that found the same.
func mark() -> int:
	return hash([games.map(func(g: Game) -> String: return g.key() + g.path), unclear, answered])


## Where each game has a folder of its own, one question for all of them.
func _gather_unclear() -> void:
	var again := true
	while again:
		again = false
		var above := {}
		for folder: String in unclear:
			if unclear[folder].size() == 1 and folder != RomPlaces.real(_root):
				var up := folder.get_base_dir()
				above[up] = above.get(up, []) + [folder]
		for up: String in above:
			if above[up].size() < 2:
				continue
			var names: Array = unclear.get(up, [])
			for folder: String in above[up]:
				names.append_array(unclear[folder])
				unclear.erase(folder)
			unclear[up] = names
			again = true
