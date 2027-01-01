class_name DisplayFiles
## Puts what was chosen on the Display page into an emulator's settings before
## it starts. All games share those, and most emulators write them again when
## they end. So what was there before is noted, and comes back for the first
## game that has no choice of its own. Who never chose anything gets no note and
## no change.

const FILES := {
	"retroarch": "/config/retroarch/retroarch.cfg", "pcsx2": "/data/PCSX2/inis/PCSX2.ini", "ppsspp": "/memstick/PSP/SYSTEM/ppsspp.ini",
	"dolphin": "/user/Config/GFX.ini", "melonds": "/config/melonDS/melonDS.toml", "azahar": "/config/azahar-emu/qt-config.ini", "cemu": "/config/Cemu/settings.xml",
}
const NOTE := "/display.json"
## Our own effects for RetroArch come from here. They end in .txt, or Godot
## would take them for its own.
const EFFECTS := "res://effects"
const SHADERS := "/shaders/uchii"


static func file_of(choice: String, o: Dictionary, dir: String) -> String:
	if o.has("core"):
		return "%s/config/retroarch/config/%s/%s.opt" % [dir, o.core, o.core]
	return dir + FILES[Emulators.program_of(choice)]


# ---- one value


## As the page has it, or the usual one when it is not there.
static func read(choice: String, o: Dictionary, dir: String) -> String:
	var file := file_of(choice, o, dir)
	if not o.has("at"):
		return o.usual
	if choice == "melonds" and o.id == "resolution" and _plain(_value(file, "3D", "Renderer")) in [null, "0"]:
		# Drawn by the processor, always as the console did.
		return "1"
	var at: Array = o.at
	if choice == "azahar" and _value(file, at[0], at[1] + "\\default") == "true":
		return o.usual
	return _known(o, _plain(_value(file, at[0], at[1])))


## In the page's own writing: 2, 2.0 and "2.000000" are the same.
static func _known(o: Dictionary, value: Variant) -> String:
	if value == null or (o.id == "effect" and value == "Off"):
		return o.usual
	for v: Array in o["values"]:
		if FastSpeed._same(value, v[0]):
			return v[0]
	return value


static func _plain(value: Variant) -> Variant:
	if value == null:
		return null
	var text: String = str(value).trim_prefix("\"").trim_suffix("\"")
	if text.begins_with("@Variant("):
		# How Qt writes numbers it has no plain form for: the last byte counts.
		var last := RegEx.create_from_string("\\\\x?([0-9a-f]+)\\)$").search(text)
		return str(last.get_string(1).hex_to_int()) if last else ""
	return text


static func _value(file: String, section: String, key: String) -> Variant:
	if not file.ends_with(".xml"):
		return EmulatorFiles.read(file, section, key)
	var found := _tag(key).search(_part(FileAccess.get_file_as_string(file) if FileAccess.file_exists(file) else "", section)[1])
	return found.get_string(1).strip_edges() if found else null


static func _put(file: String, values: Dictionary) -> void:
	if not file.ends_with(".xml"):
		EmulatorFiles.ini(file, {}, values, "=" if file.ends_with("qt-config.ini") else " = ")
		return
	var all: Variant = EmulatorFiles.text(file)
	if all == null:
		return
	var text: String = all
	for section: String in values:
		var p := _part(text, section)
		if p[1] == "":
			continue
		var inner: String = p[1]
		for key: String in values[section]:
			inner = _tag(key).sub(inner, "")
			if values[section][key] != null:
				inner = inner.strip_edges(false, true) + "\n        <%s>%s</%s>\n    " % [key, values[section][key], key]
		text = p[0] + inner + p[2]
	EmulatorFiles.write(file, text)


## Before, in and after the first `<section>`.
static func _part(text: String, section: String) -> Array[String]:
	var from := text.find("<%s>" % section)
	var to := text.find("</%s>" % section, from)
	if from < 0 or to < 0:
		return [text, "", ""]
	from += section.length() + 2
	return [text.left(from), text.substr(from, to - from), text.substr(to)]


static func _tag(key: String) -> RegEx:
	return RegEx.create_from_string("\\s*<%s>([^<]*)</%s>" % [key, key])


# ---- what a choice needs


## `{ section: { key: value } }` for one option.
static func settings(choice: String, o: Dictionary, value: String) -> Dictionary:
	if not o.has("at"):
		return {}
	var at: Array = o.at
	match choice:
		"azahar": return {at[0]: {at[1]: value, at[1] + "\\default": "false"}}
		"melonds":
			if o.id == "resolution":
				return {"3D": {"Renderer": "0" if value == "1" else "1"}, at[0]: {at[1]: value}}
		"ppsspp":
			if o.id == "textures":
				return {at[0]: {at[1]: value, "TexHardwareScaling": "False"}}
			if o.id == "effect":
				return {at[0]: {at[1]: value if value != "" else "Off"}}
	return {at[0]: {at[1]: "\"%s\"" % value if choice.begins_with("ra:") else value}}


## The same for all that is chosen, by file: `{ file: { section: ... } }`.
static func wanted(choice: String, chosen: Dictionary, dir: String) -> Dictionary:
	var out := {}
	for o in DisplayOptions.of(choice):
		if chosen.has(o.id):
			var s := settings(choice, o, chosen[o.id])
			for section: String in s:
				out.get_or_add(file_of(choice, o, dir).trim_prefix(dir), {}).get_or_add(section, {}).merge(s[section])
	if choice.begins_with("ra:") and chosen.get("effect", "") != "":
		out.get_or_add(FILES.retroarch, {}).get_or_add("", {})["video_shader_enable"] = "\"true\""
	return out


# ---- at a start


## Brings back what a game before had and this one has not.
static func give_back(id: String, dir: String, wants: Dictionary) -> void:
	var note := StoreFiles.json(dir + NOTE)
	if note.is_empty():
		return
	for file: String in note.keys():
		var put := {}
		for section: String in note[file].keys():
			for key: String in note[file][section].keys():
				if wants.get(file, {}).get(section, {}).has(key):
					continue
				var was: Array = note[file][section][key]
				# What the player changed in the emulator since then stays.
				if _is_ours(_value(dir + file, section, key), was[1]):
					put.get_or_add(section, {})[key] = was[0]
				note[file][section].erase(key)
			if note[file][section].is_empty():
				note[file].erase(section)
		if not put.is_empty() and FileAccess.file_exists(dir + file):
			_put(dir + file, put)
		if note[file].is_empty():
			note.erase(file)
	_write_note(dir, note)


static func put_in(dir: String, wants: Dictionary) -> void:
	var note := StoreFiles.json(dir + NOTE)
	for file: String in wants:
		for section: String in wants[file]:
			for key: String in wants[file][section]:
				_note(note, dir, file, section, key, wants[file][section][key], true)
	if wants.is_empty():
		return
	# First, so that nothing of ours is ever there without a note.
	_write_note(dir, note)
	for file: String in wants:
		_put(dir + file, wants[file])


## Those emulators keep what a key changed. So it counts as ours as well.
static func also(choice: String, o: Dictionary, value: String, dir: String) -> void:
	if EmulatorFiles.text(dir + NOTE) == null:
		return
	var note := StoreFiles.json(dir + NOTE)
	var s := settings(choice, o, value)
	for section: String in s:
		for key: String in s[section]:
			_note(note, dir, file_of(choice, o, dir).trim_prefix(dir), section, key, s[section][key], false)
	_write_note(dir, note)


static func _note(note: Dictionary, dir: String, file: String, section: String, key: String, value: Variant, anew: bool) -> void:
	var its: Dictionary = note.get_or_add(file, {}).get_or_add(section, {})
	var here: Variant = _value(dir + file, section, key)
	var was: Variant = its.get(key)
	if was == null or (anew and not _is_ours(here, was[1])):
		its[key] = [here, [value]]
	elif anew:
		its[key] = [was[0], [value]]
	elif value not in was[1]:
		was[1].append(value)


static func _is_ours(here: Variant, ours: Array) -> bool:
	return ours.any(func(v: Variant) -> bool: return FastSpeed._same(_plain(here), _plain(v)))


static func _write_note(dir: String, note: Dictionary) -> void:
	if note.is_empty():
		if FileAccess.file_exists(dir + NOTE):
			DirAccess.remove_absolute(dir + NOTE)
	else:
		SafeFile.write_text(dir + NOTE, JSON.stringify(note))


## What there would be without a choice. Read after the settings are in place.
static func base(choice: String, o: Dictionary, dir: String) -> String:
	var file := file_of(choice, o, dir).trim_prefix(dir)
	if o.has("at") and not (choice == "melonds" and o.id == "resolution"):
		var was: Variant = StoreFiles.json(dir + NOTE).get(file, {}).get(o.at[0], {}).get(o.at[1])
		if was is Array:
			return _known(o, _plain(was[0]))
	elif o.has("at"):
		var its: Dictionary = StoreFiles.json(dir + NOTE).get(file, {})
		if its.has("3D"):
			var renderer: Variant = its["3D"]["Renderer"][0]
			return "1" if renderer in [null, "0"] else _known(o, its[o.at[0]][o.at[1]][0])
	return read(choice, o, dir)


## Before the emulator's own settings are made ready, see EmulatorSetup.
static func before(id: String, s: EmulatorSetup.Start) -> Dictionary:
	if s.display.is_empty() and not FileAccess.file_exists(s.dir + NOTE):
		return {}
	# What the player had before ours is only in there.
	if EmulatorFiles.text(s.dir + NOTE) == null:
		return {}
	# Dolphin takes ours on its command line, for this one time.
	var wants := wanted(s.choice, s.display, s.dir) if id != "dolphin" else {}
	give_back(id, s.dir, wants)
	return wants


## After that. `args` are those for the emulator, `wants` is from `before`.
static func after(id: String, s: EmulatorSetup.Start, args: PackedStringArray, wants: Dictionary) -> PackedStringArray:
	if id == "retroarch" and not wants.is_empty():
		var now: String = s.dir + "/game.cfg"
		var its: Dictionary = wants.get(FILES.retroarch, {}).get("", {})
		# When the last game had a border, what was before that is only in here.
		var back := {}
		for key: String in its:
			var v: Variant = EmulatorFiles.read(now, "", key)
			if v != null:
				back[key] = v
		if not back.is_empty():
			EmulatorFiles.ini(s.dir + FILES.retroarch, {}, {"": back})
		put_in(s.dir, wants)
		EmulatorFiles.ini(now, {}, {"": its})
	else:
		put_in(s.dir, wants)
	match id:
		"dolphin": return _dolphin(s) + args
		"retroarch":
			var effect: String = s.display.get("effect", "")
			if effect != "" and bring_effects(s.dir):
				var at := args.find("-L")
				return args.slice(0, at) + PackedStringArray(["--set-shader", effect_file(s.dir, effect, new_drivers(s.dir))]) + args.slice(at)
	return args


static func _dolphin(s: EmulatorSetup.Start) -> PackedStringArray:
	var out := PackedStringArray()
	for o in DisplayOptions.of("dolphin"):
		if s.display.has(o.id):
			out.append_array(["-C", "Graphics.%s.%s=%s" % [o.at[0], o.at[1], s.display[o.id]]])
	return out


# ---- effects of RetroArch


## Our files, where RetroArch can read them.
static func bring_effects(dir: String) -> bool:
	var good := true
	for f in DirAccess.get_files_at(EFFECTS):
		var to := dir + SHADERS + "/" + f.trim_suffix(".txt")
		var text := FileAccess.get_file_as_string(EFFECTS + "/" + f)
		if not FileAccess.file_exists(to) or FileAccess.get_file_as_string(to) != text:
			good = SafeFile.write_text(to, text) and good
	return good


## RetroArch's older way of drawing takes one kind of effect and all others
## another. So we have both, and the way of drawing stays as it is.
static func effect_file(dir: String, effect: String, new: bool) -> String:
	return "%s%s/%s.%s" % [dir, SHADERS, effect, "slangp" if new else "glslp"]


static func new_drivers(dir: String) -> bool:
	var driver: String = EmulatorFiles.values(dir + FILES.retroarch, ["video_driver"]).get("video_driver", "")
	return driver != "gl" if driver != "" else WindowsEmulators.is_here()
