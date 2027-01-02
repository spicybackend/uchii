class_name RomPlaces
## Where folders with games and BIOS files are: found by itself, or added by
## the player. Found are the usual ones in the home folder and on each drive,
## then those other programs have in their settings (ProgramFolders), and for
## BIOS files a folder beside that with the games.
##
## Those usual ones come first and in this order: new downloads go to the first.

const GAMES: Array[String] = ["emulation/roms", "retrodeck/roms", "roms"]
const BIOS: Array[String] = ["emulation/bios", "retrodeck/bios"]
## Nobody keeps games in these, nor in a folder in there.
const SYSTEM: Array[String] = ["/bin", "/boot", "/dev", "/etc", "/lib", "/lib64", "/proc", "/sbin", "/sys", "/usr"]
## In these there can be some.
const TOO_MUCH: Array[String] = ["/home", "/media", "/mnt", "/opt", "/root", "/run", "/run/media", "/srv", "/tmp", "/var", "/var/home", "/var/mnt"]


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
static func find(wanted: Array[String], from: Array[String] = bases(), known := {}) -> Array[String]:
	var out: Array[String] = []
	for base in from:
		var inside := _folders_in(base)
		for want in wanted:
			for path in _matching(base, want.split("/"), inside):
				out.append(path)
	return once(out, known)


static func _matching(base: String, parts: PackedStringArray, inside: PackedStringArray) -> Array[String]:
	var out: Array[String] = []
	for name in inside:
		if name.to_lower() == parts[0]:
			var path := base.path_join(name)
			if parts.size() == 1:
				out.append(path)
			else:
				out.append_array(_matching(path, parts.slice(1), _folders_in(path)))
	return out


## Without the ones that are the same folder by another name.
static func once(paths: Array[String], known := {}) -> Array[String]:
	var out: Array[String] = []
	var seen := {}
	for p in paths:
		var r := _key(p, known)
		if not seen.has(r):
			seen[r] = true
			out.append(p)
	return out


## The same for every name of a folder. On Windows its case does not matter.
## `known`: those of this round, as following links takes longest of all here.
static func _key(path: String, known := {}) -> String:
	if not known.has(path):
		known[path] = key_of(real(path))
	return known[path]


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
	return _chosen("roms", bases(), {})


static func bios() -> Array[String]:
	return _chosen("bios", bases(), {})


## `{ key: true }` of the folders the player took out, see `key_of`.
static func left_out(kind: String) -> Dictionary:
	return keys_of(Prefs.read(kind + "/left_out"))


## The same for every name of a folder that has no links in it.
static func key_of(real_path: String) -> String:
	return real_path.to_lower() if WindowsEmulators.is_here() else real_path


## Whether `key`, see `key_of`, is in a folder the player took out, or is one.
## The nearest counts: one of `mine` in there was added by hand.
static func is_out(key: String, out: Dictionary, mine: Dictionary) -> bool:
	while not out.is_empty() and not mine.has(key):
		if out.has(key):
			return true
		if key == key.get_base_dir():
			break
		key = key.get_base_dir()
	return false


## `{ key: true }` of `folders`.
static func keys_of(folders: Array, known := {}) -> Dictionary:
	var out := {}
	for p: Variant in folders:
		out[_key(str(p), known)] = true
	return out


## `known`: see _key.
static func _chosen(kind: String, from: Array[String], known: Dictionary) -> Array[String]:
	var key := func(p: String) -> String: return _key(p, known)
	var all: Array[String] = []
	for p: Variant in Prefs.read(kind + "/folders"):
		if p is String:
			all.append(p)
	var gone := keys_of(Prefs.read(kind + "/left_out"), known)
	var mine := keys_of(all, known)
	all.append_array(find(_usual(kind), from, known).filter(func(p: String) -> bool: return not is_out(key.call(p), gone, mine)))
	all = once(all, known)
	# One in another that is looked through anyway would only be a second row.
	var more := once(_more(kind, from, known), known)
	var around: Array = (all + more).map(key)
	var has := all.map(key)
	for p in more:
		var k: String = key.call(p)
		if not is_out(k, gone, mine) and k not in has and not around.any(func(o: String) -> bool: return _is_in(k, o, kind)):
			all.append(p)
	return all


static func _usual(kind: String) -> Array[String]:
	return GAMES if kind == "roms" else BIOS


## What is found in other ways than by its usual name.
static func _more(kind: String, from: Array[String], known: Dictionary) -> Array[String]:
	var out: Array[String] = []
	# A test run has its own folders, and never reads the settings of the player.
	var own := home() if OS.get_environment("UCHII_ROM_BASES") == "" else from[0] if not from.is_empty() else ""
	var keys: Array = []
	for p in ProgramFolders.of(kind, own):
		if keys.is_empty():
			keys = (from + [own]).map(func(o: String) -> String: return _key(o, known))
		if DirAccess.dir_exists_absolute(p) and _is_fit(_key(p, known), keys):
			out.append(p)
	if WindowsEmulators.is_here():
		out.append_array(_retrobat(kind, from))
	if kind == "bios":
		for p in _chosen("roms", from, known):
			out.append_array(_matching(p.get_base_dir(), ["bios"], _folders_in(p.get_base_dir())))
	return out


static func _retrobat(kind: String, from: Array[String]) -> Array[String]:
	var out: Array[String] = []
	out.assign(from.map(func(base: String) -> String: return base.path_join("RetroBat/" + kind)).filter(func(p: String) -> bool: return DirAccess.dir_exists_absolute(p)))
	return out


## Whether all of a folder may be looked through: not a whole drive, not the home
## folder or what holds it, and nothing of the system. `own`: the home folder and
## the drives.
static func _is_fit(key: String, own: Array) -> bool:
	if key in TOO_MUCH or not key.trim_suffix("/").contains("/") or own.any(func(o: String) -> bool: return o == key or o.begins_with(key + "/")):
		return false
	var system := SYSTEM.duplicate()
	if WindowsEmulators.is_here():
		# Like /home, also when the home folder in use is somewhere else.
		if key == _key(home().get_base_dir()):
			return false
		system.assign([_key(WindowsEmulators.named("SystemRoot"))])
		if key in ["ProgramFiles", "ProgramFiles(x86)", "ProgramData"].map(func(v: String) -> String: return _key(WindowsEmulators.named(v))):
			return false
	return not system.any(func(s: String) -> bool: return key == s or key.begins_with(s + "/"))


## Whether a look through `outer` comes by `key` too.
static func _is_in(key: String, outer: String, kind: String) -> bool:
	if key == outer or not key.begins_with(outer.trim_suffix("/") + "/"):
		return false
	var between := key.trim_prefix(outer).split("/", false)
	if between.size() > (RomScan.DEEPEST if kind == "roms" else Bios.DEEPEST):
		return false
	return not Array(between).any(func(name: String) -> bool: return name.begins_with(".") or (kind == "roms" and name.to_lower() in RomScan.SKIP))


## Adds a folder, or brings one back that was taken out.
static func add(kind: String, path: String) -> void:
	var key := _key(path)
	Prefs.write(kind + "/left_out", Prefs.read(kind + "/left_out").filter(func(p: Variant) -> bool: return _key(str(p)) != key))
	if not (games() if kind == "roms" else bios()).any(func(p: String) -> bool: return _key(p) == key):
		Prefs.write(kind + "/folders", Prefs.read(kind + "/folders") + [path])


static func remove(kind: String, path: String) -> void:
	var key := _key(path)
	var from := bases()
	var found := find(_usual(kind), from) + _more(kind, from, {})
	Prefs.write(kind + "/folders", Prefs.read(kind + "/folders").filter(func(p: Variant) -> bool: return _key(str(p)) != key))
	# One that was added can be in another that is looked through.
	var is_around := (games() if kind == "roms" else bios()).any(func(p: String) -> bool: return _is_in(key, _key(p), kind))
	if (is_around or found.any(func(p: String) -> bool: return _key(p) == key)) and not left_out(kind).has(key):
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
