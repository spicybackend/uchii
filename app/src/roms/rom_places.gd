class_name RomPlaces
## Where folders with games and BIOS files are: found by itself, or added by
## the player.

const GAMES: Array[String] = ["emulation/roms", "retrodeck/roms", "roms"]
const BIOS: Array[String] = ["emulation/bios", "retrodeck/bios"]


static func home() -> String:
	return WindowsEmulators.named("USERPROFILE") if WindowsEmulators.is_here() else OS.get_environment("HOME")


## The home folder and every card and drive.
static func bases() -> Array[String]:
	var out: Array[String] = []
	var custom := OS.get_environment("UCHII_ROM_BASES")
	if custom != "":
		out.assign(custom.split(";" if WindowsEmulators.is_here() else ":", false))
		return out
	if WindowsEmulators.is_here():
		out.append(home())
		for i in DirAccess.get_drive_count():
			out.append(DirAccess.get_drive_name(i) + "/")
		return out
	out.append(OS.get_environment("HOME"))
	# Drives are straight in these folders or in one named after the player.
	for root: String in ["/run/media", "/media", "/mnt"]:
		for one in _folders_in(root):
			out.append(root + "/" + one)
			for two in _folders_in(root + "/" + one):
				out.append(root + "/" + one + "/" + two)
	return out


## The folders in `wanted` that exist under `from`, each once. Case does not
## matter: on a card from Windows `ROMs` and `roms` are the same folder.
static func find(wanted: Array[String], from: Array[String] = bases()) -> Array[String]:
	var out: Array[String] = []
	for base in from:
		for want in wanted:
			for path in _matching(base, want.split("/")):
				out.append(path)
	return once(out)


static func _matching(base: String, parts: PackedStringArray) -> Array[String]:
	var out: Array[String] = []
	for name in _folders_in(base):
		if name.to_lower() == parts[0]:
			var path := base.path_join(name)
			if parts.size() == 1:
				out.append(path)
			else:
				out.append_array(_matching(path, parts.slice(1)))
	return out


## Without the ones that are the same folder by another name.
static func once(paths: Array[String]) -> Array[String]:
	var out: Array[String] = []
	var seen := {}
	for p in paths:
		var r := real(p)
		if not seen.has(r):
			seen[r] = true
			out.append(p)
	return out


## The path with every link in it followed.
static func real(path: String) -> String:
	var whole_path := path.replace("\\", "/").simplify_path() if WindowsEmulators.is_here() else path.simplify_path()
	# "" on Linux, the drive on Windows.
	var top := "" if path.begins_with("/") else whole_path.left(2)
	var d := DirAccess.open(top + "/") if top == "" or top.ends_with(":") else null
	if d == null:
		return whole_path
	var done := top
	var todo := Array(whole_path.trim_prefix(top).split("/", false))
	var links := 0
	while not todo.is_empty():
		var next: String = done + "/" + todo.pop_front()
		if links < 40 and d.is_link(next):
			links += 1
			var to := d.read_link(next)
			if WindowsEmulators.is_here():
				to = to.replace("\\", "/").trim_prefix("//?/")
			var whole := (to if to.is_absolute_path() else done + "/" + to).simplify_path()
			top = "" if whole.begins_with("/") else whole.left(2)
			todo = Array(whole.trim_prefix(top).split("/", false)) + todo
			done = top
		else:
			done = next
	return done if done != top else top + "/"


## The folders to look for games in: found and added, without the ones the
## player took out.
static func games() -> Array[String]:
	return _chosen(GAMES, "roms/folders", "roms/left_out")


static func bios() -> Array[String]:
	return _chosen(BIOS, "bios/folders", "bios/left_out")


static func _chosen(wanted: Array[String], added: String, left_out: String) -> Array[String]:
	var all: Array[String] = []
	for p: Variant in Prefs.read(added):
		if p is String:
			all.append(p)
	var out: Array = Prefs.read(left_out)
	var gone := out.map(func(p: Variant) -> String: return real(str(p)))
	all.append_array(find(wanted).filter(func(p: String) -> bool: return real(p) not in gone))
	return once(all)


## Adds a folder, or brings one back that was taken out.
static func add(kind: String, path: String) -> void:
	var out: Array = Prefs.read(kind + "/left_out").filter(func(p: Variant) -> bool: return real(str(p)) != real(path))
	Prefs.write(kind + "/left_out", out)
	var all: Array = Prefs.read(kind + "/folders").duplicate()
	var found := find(GAMES if kind == "roms" else BIOS)
	if not (all + found).any(func(p: Variant) -> bool: return real(str(p)) == real(path)):
		all.append(path)
		Prefs.write(kind + "/folders", all)


static func remove(kind: String, path: String) -> void:
	Prefs.write(kind + "/folders", Prefs.read(kind + "/folders").filter(func(p: Variant) -> bool: return real(str(p)) != real(path)))
	if find(GAMES if kind == "roms" else BIOS).any(func(p: String) -> bool: return real(p) == real(path)):
		Prefs.write(kind + "/left_out", Prefs.read(kind + "/left_out") + [path])
	elif kind == "roms" and real(Prefs.read(RommPlaces.PREF)) == real(path):
		# Nothing waits for a folder that is not on the list.
		Prefs.write(RommPlaces.PREF, "")


## A path to show: from the home folder or the card on, not from the root. Of
## one longer than `most` the end is kept, which tells folders apart.
static func short(path: String, most := 60) -> String:
	var own := home()
	var parts := Array(path.split("/", false))
	if path == own or path.begins_with(own + "/"):
		parts = ["Home"] + Array(path.trim_prefix(own).split("/", false))
	else:
		for root: String in ["/run/media/", "/media/", "/mnt/"]:
			if path.begins_with(root):
				parts = Array(path.trim_prefix(root).split("/", false))
				# /run/media/<player>/<card>
				if parts.size() > 1 and parts[0] == OS.get_environment("USER"):
					parts.remove_at(0)
				break
	var out := " > ".join(parts)
	while out.length() > most and parts.size() > 1:
		parts.remove_at(0)
		out = "… > " + " > ".join(parts)
	return out


static func _folders_in(path: String) -> PackedStringArray:
	return DirAccess.get_directories_at(path) if DirAccess.dir_exists_absolute(path) else PackedStringArray()
