class_name SendPack
## Which files make up a game on this device, and whether they can go to the
## player's RomM server. The first is the one that RomM names the game after,
## and the one an emulator opens.

## Why a game cannot be sent.
const WHY := {
	"gone": "It is not here any more.",
	"folder": "It is a whole folder of files, and Uchii can only send games of one file or of discs.",
	"parts": "One of its files is missing here, so it would not work there either.",
	"name": "One of its files has a name that Uchii cannot use there. Rename it, then try again.",
	"system": "Uchii does not send games of this system.",
}


## `[why not, files]`, with `[path below its folder, whole path, bytes, time]`
## for each file. Reads the lists of discs, so better on a worker.
static func look(system: String, path: String) -> Array:
	if system in RommSystems.HIDDEN:
		return ["system", []]
	if DirAccess.dir_exists_absolute(path) or path.get_file().to_upper() == "EBOOT.PBP" or path.get_extension().to_lower() == "rpx":
		return ["folder", []]
	if not FileAccess.file_exists(path):
		return ["gone", []]
	var all: Array[String] = [path]
	var at := 0
	while at < all.size():
		if all[at].get_extension().to_lower() in RomFiles.SHEETS:
			for part in RomFiles.parts_of(all[at]):
				if part in all:
					continue
				if FileAccess.file_exists(part):
					all.append(part)
				elif part.get_extension().to_lower() != "sub":
					# Only that one may be missing: few games need it.
					return ["parts", []]
		at += 1
	var top := folder_of(path)
	var out := []
	for one in all:
		var below := one.trim_prefix(top)
		if not one.begins_with(top):
			return ["folder", []]
		if not Array(below.split("/")).all(RommList.is_safe):
			return ["name", []]
		if FileAccess.get_size(one) <= 0:
			return ["parts", []]
		out.append([below, one, FileAccess.get_size(one), FileAccess.get_modified_time(one)])
	return ["", out]


## With a slash at the end, which that of a whole drive has already.
static func folder_of(path: String) -> String:
	return path.get_base_dir().trim_suffix("/") + "/"


static func bytes_of(files: Array) -> int:
	return files.reduce(func(sum: int, f: Array) -> int: return sum + int(f[2]), 0)


## `{ path below its folder: true }` of those the server has as they are here.
static func there(files: Array, twin: RommGame) -> Dictionary:
	var out := {}
	for f: Array in files:
		for t: Array in twin.files:
			if t[1] == f[0] and t[2] == int(f[2]):
				out[f[0]] = true
	return out


## The server has a file with one of these names, but it is another one.
static func clashes(files: Array, twin: RommGame) -> bool:
	return files.any(func(f: Array) -> bool: return twin.files.any(func(t: Array) -> bool: return t[1] == f[0] and t[2] != int(f[2])))
