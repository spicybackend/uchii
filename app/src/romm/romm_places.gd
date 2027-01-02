class_name RommPlaces
## Where games from the player's RomM server go: a folder of their system in a
## folder with ROMs, and what is not whole yet in a hidden one beside it.

const PREF := "romm/folder"
## In the folder of a system. The search for games passes hidden ones over.
const PARTS := ".uchii"


## The folder with ROMs that new games go to: the player's choice, else the
## first one there is, else a new one in the home folder. A chosen one stays the
## choice while its card is out, or games would end up on another drive.
static func folder() -> String:
	var all := RomPlaces.games()
	var chosen: String = Prefs.read(PREF)
	for path in all:
		if chosen != "" and RomPlaces.real(path) == RomPlaces.real(chosen):
			return path
	if chosen != "" and not DirAccess.dir_exists_absolute(chosen) and not Prefs.read("roms/left_out").any(func(p: Variant) -> bool: return RomPlaces.real(str(p)) == RomPlaces.real(chosen)):
		return chosen
	for path in all:
		if DirAccess.dir_exists_absolute(path):
			return path
	return usual()


## The same to show in a list, from what the last look found, see
## RomLibrary.places. So no drive is asked.
static func shown(places: Dictionary) -> String:
	var chosen: String = Prefs.read(PREF)
	if chosen in places.roms or (chosen != "" and not places.there.has(chosen) and chosen not in Prefs.read("roms/left_out")):
		return chosen
	for path: String in places.roms:
		if places.there.has(path):
			return path
	return RomPlaces.first_base().path_join("ROMs")


## The folder the player chose is not here now. The usual one is made when it is
## missing, unless it is a link to a card.
static func is_out() -> bool:
	var dir := folder()
	if Prefs.read(PREF) == "" or DirAccess.dir_exists_absolute(dir):
		return false
	var above := DirAccess.open(dir.get_base_dir())
	return dir != usual() or (above != null and above.is_link(dir))


static func usual() -> String:
	return RomPlaces.bases()[0].path_join("ROMs")


## What the player can choose from.
static func choices() -> Array[String]:
	var out := RomPlaces.games()
	if folder() not in out:
		out.append(folder())
	return out


## The folder of `system` in `root`, whatever it is called there, with every
## link followed. "" when there is none.
static func find_system(root: String, system: String) -> String:
	if not DirAccess.dir_exists_absolute(root):
		return ""
	if RomSystems.by_folder(root.get_file()) == system:
		return RomPlaces.real(root)
	var all := Array(DirAccess.get_directories_at(root)).filter(func(name_: String) -> bool: return RomSystems.by_folder(name_) == system)
	all.sort()
	return "" if all.is_empty() else RomPlaces.real(root.path_join(system if system in all else all[0]))


## The same, but makes it when there is none. "" when that cannot be.
static func system_folder(root: String, system: String) -> String:
	if not DirAccess.dir_exists_absolute(root):
		if root != usual() or DirAccess.make_dir_recursive_absolute(root) != OK:
			return ""
		if root not in RomPlaces.games():
			# The player took it off the list once. Now there are games in it.
			RomPlaces.add("roms", root)
	var there := find_system(root, system)
	if there == "" and DirAccess.make_dir_absolute(root.path_join(system)) == OK:
		there = RomPlaces.real(root.path_join(system))
	return there


## Where the parts of a game are until all of them are here: beside the place
## it gets, so that the last step is only a new name.
static func part_folder(dir: String, g: RommGame) -> String:
	return "%s/%s/%s" % [dir, PARTS, (g.system + "/" + g.name_there).md5_text().left(16)]


## Removes such a folder with everything in it, and nothing else. A link in it
## is removed, not followed.
static func drop_parts(path: String) -> void:
	if path.get_base_dir().get_file() != PARTS or RomPlaces.real(path) != path:
		return
	_empty(path)
	DirAccess.remove_absolute(path)
	# Only when nothing else is in it.
	DirAccess.remove_absolute(path.get_base_dir())


static func _empty(path: String) -> void:
	var d := DirAccess.open(path)
	if d == null:
		return
	d.include_hidden = true
	for f in d.get_files():
		d.remove(f)
	for sub in d.get_directories():
		if not d.is_link(sub):
			_empty(path + "/" + sub)
		d.remove(sub)


## Whether anything has this name, a link that leads nowhere too.
static func is_taken(path: String) -> bool:
	if FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path):
		return true
	var d := DirAccess.open(path.get_base_dir())
	return d != null and d.is_link(path)


## Bytes that are free there, 0 when its drive is not here.
static func free_in(dir: String) -> int:
	while dir != "/" and dir != "" and not DirAccess.dir_exists_absolute(dir):
		# Above "E:/" there is only "E:/" again.
		if dir.get_base_dir() == dir:
			return 0
		dir = dir.get_base_dir()
	var d := DirAccess.open(dir)
	return d.get_space_left() if d else 0
