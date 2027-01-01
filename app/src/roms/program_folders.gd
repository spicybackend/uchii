class_name ProgramFolders
## Where other programs keep their games and BIOS files, as their own settings
## say it: EmuDeck, RetroDECK and ES-DE. The files are read as text and never
## run, also those that are scripts. Whether a folder is there and may be used
## is up to RomPlaces.
##
## Looked up in January 2027: EmuDeck ad84bdb (functions/helperFunctions.sh) and
## for Windows a64e0c3 (functions/JSONtoPS1.ps1), RetroDECK 5f258d8
## (functions/other_functions.sh, convert_cfg_to_json.sh), ES-DE 6cfa6f8
## (FileData::getROMDirectory, Settings::saveFile).

## Much longer than any of them. What is longer is something else.
const MOST := 1 << 20
## Names for the home folder at the start of a path.
const HOMES: Array[String] = ["~", "$HOME", "${HOME}", "%USERPROFILE%", "$env:USERPROFILE"]
const KEYS := {
	"sh": {"roms": "romsPath", "bios": "biosPath"},
	"ps1": {"roms": "romsPath", "bios": "biosPath"},
	"cfg": {"roms": "roms_folder", "bios": "bios_folder"},
	"json": {"roms": "roms_path", "bios": "bios_path"},
	"xml": {"roms": "ROMDirectory"},
}

## `{ file: [changed, size, { kind: path as it is written there }] }`. The
## settings ask on the main thread and the looks for games on a worker.
static var _seen := {}
static var _lock := Mutex.new()


## The folders for `kind`, "roms" or "bios", as whole paths.
static func of(kind: String, home: String) -> Array[String]:
	var out: Array[String] = []
	for files: Array in _files(home):
		for file: String in files:
			if FileAccess.file_exists(file):
				var path := whole(_read(file).get(kind, ""), home)
				if path != "":
					out.append(path)
				# The ones after it are from older versions.
				break
	return out


static func _files(home: String) -> Array:
	var es_de := [home + "/ES-DE/settings/es_settings.xml"]
	if WindowsEmulators.is_here():
		var own := WindowsEmulators.named("APPDATA") if home == RomPlaces.home() else home + "/AppData/Roaming"
		return [[own + "/EmuDeck/settings.ps1", home + "/EmuDeck/settings.ps1"], es_de]
	var deck := home + "/.var/app/net.retrodeck.retrodeck/config/retrodeck/retrodeck."
	return [[home + "/.config/EmuDeck/settings.sh", home + "/emudeck/settings.sh"], [deck + "json", deck + "cfg"], es_de]


## Only read again when it changed.
static func _read(file: String) -> Dictionary:
	var mark := [FileAccess.get_modified_time(file), FileAccess.get_size(file)]
	_lock.lock()
	var was: Array = _seen.get(file, [])
	_lock.unlock()
	if was.slice(0, 2) == mark:
		return was[2]
	var f := FileAccess.open(file, FileAccess.READ)
	if f == null or f.get_length() > MOST:
		return {}
	var out := written(_text(f.get_buffer(f.get_length())), file.get_extension())
	_lock.lock()
	_seen[file] = mark + [out]
	_lock.unlock()
	return out


## PowerShell writes UTF-16 unless it is told not to.
static func _text(bytes: PackedByteArray) -> String:
	if bytes.size() > 1 and bytes[0] == 0xFF and bytes[1] == 0xFE:
		return bytes.slice(2).get_string_from_utf16()
	return "" if bytes.has(0) else bytes.get_string_from_utf8().trim_prefix("\uFEFF")


## `{ "roms": path, "bios": path }` as a settings file of this type has them.
## What is not there is left out.
static func written(text: String, type: String) -> Dictionary:
	var out := {}
	var keys: Dictionary = KEYS[type]
	var paths: Variant = null
	if type == "json":
		var all: Variant = StoreFiles.parse(text)
		paths = all.get("paths") if all is Dictionary else null
	for kind: String in keys:
		var value: Variant = null
		match type:
			"json": value = paths.get(keys[kind]) if paths is Dictionary else null
			"xml": value = _in_xml(text, keys[kind])
			_: value = _in_lines(text, keys[kind], type)
		if value is String and value.strip_edges() != "":
			out[kind] = value.strip_edges()
	return out


## The last one counts, as when the file is run.
static func _in_lines(text: String, key: String, type: String) -> String:
	var found := RegEx.create_from_string("(?m)^[ \\t]*(?:export[ \\t]+)?\\$?%s[ \\t]*=[ \\t]*(.*)$" % key).search_all(text)
	if found.is_empty():
		return ""
	var value := found[-1].get_string(1).strip_edges()
	if value.left(1) in ["\"", "'"]:
		return value.substr(1).get_slice(value[0], 0)
	# EmuDeck writes a path with spaces without quotes.
	value = value.get_slice(" #", 0)
	return value.replace("\\ ", " ") if type == "sh" else value


static func _in_xml(text: String, key: String) -> String:
	var out := ""
	text = RegEx.create_from_string("(?s)<!--.*?-->").sub(text, "", true)
	for tag in RegEx.create_from_string("<string\\s(?:[^>\"']|\"[^\"]*\"|'[^']*')*>").search_all(text):
		var has := {}
		for m in RegEx.create_from_string("(\\w+)\\s*=\\s*(?:\"([^\"]*)\"|'([^']*)')").search_all(tag.get_string()):
			has[m.get_string(1)] = (m.get_string(2) + m.get_string(3)).xml_unescape()
		if has.get("name") == key:
			out = has.get("value", "")
	return out


## With the home folder in it. "" when it does not start at the top of a drive.
static func whole(path: String, home: String, es_de := _es_de()) -> String:
	if WindowsEmulators.is_here():
		path = path.replace("\\", "/")
	for name: String in HOMES:
		if path == name or path.begins_with(name + "/"):
			path = home + path.trim_prefix(name)
			break
	if path.begins_with("%ESPATH%") and es_de != "":
		path = es_de + path.trim_prefix("%ESPATH%")
	var is_whole := path.substr(1, 2) == ":/" if WindowsEmulators.is_here() else path.begins_with("/")
	return path.simplify_path() if is_whole else ""


## The folder ES-DE itself is in. On Linux it is mostly an AppImage, which gets
## another one at each start.
static func _es_de() -> String:
	return WindowsEmulators.named("ProgramFiles") + "/ES-DE" if WindowsEmulators.is_here() else ""
