class_name WiiSetup
## Writes the controllers for Dolphin: the one a Wii game gets, and the pad of
## GameCube games. Only in Uchii's own folder for Dolphin.
##
## What the player set inside Dolphin is never lost:
## - While they chose nothing in Uchii, a file that differs from what Uchii
##   wrote last is left alone. Only the controller's name is set.
## - Once they choose something in Uchii, that counts. Before Uchii writes over
##   theirs, it is kept as a profile, which Dolphin can load too, and the page
##   offers it as "As set in Dolphin". Games without a choice go on with it.
## - What they change in Dolphin while a choice of Uchii's is in use is kept the
##   same way, but only for who picks it: it was meant for that one game.
##
## On Windows an Xbox controller has other names for its buttons than all
## others, see SpeedUp.dolphin_here. Everything here and in the note has the
## names of the others, and only the files have those of the controller of now.

## `{ section: what Uchii wrote last, "own": the profile with the player's own
## Remote, "for_all": games without a choice use that, "is_choice": what stands
## there now was chosen in Uchii }`
const NOTE := "/wii_controls.json"
const REMOTE := ["WiimoteNew.ini", "Wiimote1", "Wiimote"]
const PAD := ["GCPadNew.ini", "GCPad1", "GCPad"]
## Dolphin's numbers for what is in port 1, and the settings for the start only.
const PORT := "Dolphin.Core.SIDevice0="
const REMOTE_ON := "Wiimote.Wiimote1.Source="
const EMPTY := "0"
const CUBE := "6"

## What Uchii up to 0.4.0 wrote, without a note about it. It stays like this
## when the usual buttons change: old files are known by it.
const FIRST_REMOTE := {
	"Source": "1", "Extension": "Nunchuk", "Buttons/A": "`Button S`", "Buttons/B": "`Trigger R`", "Buttons/1": "`Button W`", "Buttons/2": "`Button N`", "Buttons/-": "Back", "Buttons/+": "Start", "Buttons/Home": "`Thumb R`",
	"D-Pad/Up": "`Pad N`", "D-Pad/Down": "`Pad S`", "D-Pad/Left": "`Pad W`", "D-Pad/Right": "`Pad E`",
	"IR/Up": "`Right Y+`", "IR/Down": "`Right Y-`", "IR/Left": "`Right X-`", "IR/Right": "`Right X+`", "Shake/X": "`Button E`", "Shake/Y": "`Button E`", "Shake/Z": "`Button E`",
	"Nunchuk/Buttons/C": "`Shoulder L`", "Nunchuk/Buttons/Z": "`Trigger L`",
	"Nunchuk/Stick/Up": "`Left Y+`", "Nunchuk/Stick/Down": "`Left Y-`", "Nunchuk/Stick/Left": "`Left X-`", "Nunchuk/Stick/Right": "`Left X+`", "Rumble/Motor": "Motor",
}
const FIRST_PAD := {
	"Buttons/A": "`Button S`", "Buttons/B": "`Button W`", "Buttons/X": "`Button E`", "Buttons/Y": "`Button N`", "Buttons/Z": "`Shoulder R`", "Buttons/Start": "Start",
	"Main Stick/Up": "`Left Y+`", "Main Stick/Down": "`Left Y-`", "Main Stick/Left": "`Left X-`", "Main Stick/Right": "`Left X+`",
	"C-Stick/Up": "`Right Y+`", "C-Stick/Down": "`Right Y-`", "C-Stick/Left": "`Right X-`", "C-Stick/Right": "`Right X+`",
	"Triggers/L": "`Trigger L`", "Triggers/R": "`Trigger R`", "Triggers/L-Analog": "`Trigger L`", "Triggers/R-Analog": "`Trigger R`",
	"D-Pad/Up": "`Pad N`", "D-Pad/Down": "`Pad S`", "D-Pad/Left": "`Pad W`", "D-Pad/Right": "`Pad E`", "Rumble/Motor": "Motor",
}


## Dolphin's folder of Uchii's settings.
static func folder() -> String:
	return ProjectSettings.globalize_path("user://emulators/dolphin")


# ---- at a start


## Sets everything up for one game, and returns what to add to the command.
## `game`: its key.
static func write(dir: String, system: String, game: String, pad: String) -> PackedStringArray:
	_write_pad(dir, pad)
	if system != "wii":
		return PackedStringArray()
	var kind := now(dir, game)
	var is_chosen := WiiControls.wanted(game) != ""
	if kind != "gamecube":
		_write_remote(dir, kind, pad)
		_add_note(dir, "is_choice", is_chosen and kind != WiiControls.OWN)
	return _only(kind, _port(dir)) if is_chosen and kind != WiiControls.OWN else PackedStringArray()


## One controller, not two that both hear the same buttons. It is said for this
## start only, so nothing has to be put back for the next game. What the player
## plugged into port 1 inside Dolphin, such as a real adapter, stays there.
static func _only(kind: String, port: String) -> PackedStringArray:
	var out := PackedStringArray()
	if kind == "gamecube":
		out.append_array(["-C", REMOTE_ON + EMPTY])
		if port == EMPTY:
			out.append_array(["-C", PORT + CUBE])
	elif port == CUBE:
		out.append_array(["-C", PORT + EMPTY])
	return out


static func _port(dir: String) -> String:
	var port: Variant = EmulatorFiles.read(dir + "/user/Config/Dolphin.ini", "Core", "SIDevice0")
	return port if port != null else CUBE


static func _write_remote(dir: String, kind: String, pad: String) -> void:
	var is_own := kind == WiiControls.OWN
	if is_own and _is_own(dir, REMOTE, FIRST_REMOTE) and not _note(dir).get("is_choice", false):
		_name_pad(dir, REMOTE, pad)
		return
	if not _take_over(dir, REMOTE, FIRST_REMOTE):
		return
	# Profiles do not say whether the Remote is there.
	_put(dir, REMOTE, {"Source": "1"}.merged(section_in(_own_file(dir), "Profile"), true) if is_own else WiiControls.section(kind), pad)


static func _write_pad(dir: String, pad: String) -> void:
	if is_pad_own(dir):
		_name_pad(dir, PAD, pad)
		return
	if not _take_over(dir, PAD, FIRST_PAD):
		return
	_put(dir, PAD, WiiControls.section("gamecube"), pad)


# ---- whose it is


## The kind a game starts with now, see WiiControls. OWN when the player set the
## Remote up inside Dolphin and chose nothing in Uchii.
static func now(dir: String, game: String) -> String:
	var kind := WiiControls.wanted(game)
	if kind != "" and (kind != WiiControls.OWN or has_own(dir)):
		return kind
	var note := _note(dir)
	var is_theirs: bool = note.get("for_all", false) or (not note.get("is_choice", false) and _is_own(dir, REMOTE, FIRST_REMOTE))
	return WiiControls.OWN if is_theirs and has_own(dir) and not WiiControls.is_taken(WiiControls.FIRST) else WiiControls.FIRST


## There is a Remote the player set up inside Dolphin, in use or kept.
static func has_own(dir: String) -> bool:
	return _is_own(dir, REMOTE, FIRST_REMOTE) or FileAccess.file_exists(_own_file(dir))


static func _own_file(dir: String) -> String:
	return _profile(dir, REMOTE, _note(dir).get("own", ""))


## What the player set up inside Dolphin is kept there under this name, or "".
static func kept_as(dir: String) -> String:
	return _note(dir).get("own", "") if FileAccess.file_exists(_own_file(dir)) else ""


## The GameCube pad is as the player set it up inside Dolphin, and counts.
static func is_pad_own(dir: String) -> bool:
	return not WiiControls.is_taken("gamecube") and _is_own(dir, PAD, FIRST_PAD)


## Somebody else than Uchii wrote what stands there now.
static func _is_own(dir: String, what: Array, first: Dictionary) -> bool:
	var here := section_in(_file(dir, what), what[1])
	return not here.is_empty() and _plain(here) != _plain(_note(dir).get(what[1], first))


## Back from the names of an Xbox controller on Windows. No other one has these,
## so it does no harm elsewhere, and a file of 0.4.0, which had the wrong ones,
## is known like one that was put right.
static func _common(value: String) -> String:
	if value == "`Motor L` | `Motor R`":
		return "Motor"
	for pair: Array in [["Button A", "Button S"], ["Button B", "Button E"], ["Button X", "Button W"], ["Button Y", "Button N"]]:
		value = value.replace("`%s`" % pair[0], "`%s`" % pair[1])
	return value


## With the names for the controller of now. `device`: as in Dolphin's file.
static func _named(value: String, device: String) -> String:
	if not WindowsEmulators.is_here():
		return value
	return SpeedUp.dolphin_here(_common(value), "XInput Controller" if device.begins_with("XInput/") else "")


## The usual values are left out when Dolphin saves the file itself, and the
## name of the controller changes with the controller.
static func _plain(section: Dictionary) -> Dictionary:
	var out := {}
	for key: String in section:
		var usual: String = {"Source": "1", "Extension": "None", "Options/Sideways Wiimote": "False"}.get(key, "")
		if key != "Device" and section[key] != usual:
			out[key] = _common(section[key])
	return out


## Keeps what the player set up inside Dolphin before it is written over. False
## when there was no room for that, or it cannot be read: then it must stay as it is.
static func _take_over(dir: String, what: Array, first: Dictionary) -> bool:
	# Held by somebody, so nobody knows whose it is.
	if EmulatorFiles.text(_file(dir, what)) == null or EmulatorFiles.text(dir + NOTE) == null:
		return false
	if not _is_own(dir, what, first):
		return true
	var n := 1
	while FileAccess.file_exists(_profile(dir, what, "Before Uchii %d" % n)):
		n += 1
	var name := "Before Uchii %d" % n
	var here := section_in(_file(dir, what), what[1])
	if not EmulatorFiles.write(_profile(dir, what, name), _text("Profile", here)):
		return false
	print("Dolphin: kept the player's own controller as \"%s\"" % name)
	if what != REMOTE:
		return true
	var note := _note(dir)
	if not note.get("is_choice", false):
		_add_note(dir, "for_all", true)
	elif note.get("for_all", false):
		return true
	_add_note(dir, "own", name)
	return true


# ---- files


static func _file(dir: String, what: Array) -> String:
	return dir + "/user/Config/" + what[0]


static func _profile(dir: String, what: Array, name: String) -> String:
	return "" if name == "" else "%s/user/Config/Profiles/%s/%s.ini" % [dir, what[2], name]


static func _note(dir: String) -> Dictionary:
	var all: Variant = EmulatorFiles.text(dir + NOTE)
	var j: Variant = JSON.parse_string(all) if all != null and all != "" else null
	return j if j is Dictionary else {}


static func _add_note(dir: String, key: String, value: Variant) -> void:
	if EmulatorFiles.text(dir + NOTE) == null:
		return
	var note := _note(dir)
	if note.get(key) != value:
		note[key] = value
		EmulatorFiles.write(dir + NOTE, JSON.stringify(note, "\t"))


## Everything in one `[section]` of a settings file.
static func section_in(path: String, name: String) -> Dictionary:
	var out := {}
	var is_in := false
	var all: Variant = EmulatorFiles.text(path) if path != "" else null
	for line: String in all.split("\n") if all != null else PackedStringArray():
		if line.begins_with("["):
			is_in = line.strip_edges() == "[%s]" % name
		elif is_in and line.contains("="):
			out[line.get_slice("=", 0).strip_edges()] = line.substr(line.find("=") + 1).strip_edges()
	return out


static func _text(name: String, values: Dictionary) -> String:
	var out := "[%s]\n" % name
	for key: String in values:
		out += "%s = %s\n" % [key, values[key]]
	return out


## The player's own buttons, for the controller of now.
static func _name_pad(dir: String, what: Array, pad: String) -> void:
	if pad == "":
		return
	var device := SpeedUp.dolphin_pad(pad)
	var here := section_in(_file(dir, what), what[1])
	for key: String in here:
		here[key] = _named(here[key], device)
	here["Device"] = device
	EmulatorFiles.ini(_file(dir, what), {}, {what[1]: here})


## Puts the whole section there. The others, for more players, stay.
static func _put(dir: String, what: Array, values: Dictionary, pad: String) -> void:
	var path := _file(dir, what)
	var all: Variant = EmulatorFiles.text(path)
	if all == null:
		return
	var before: String = all.replace("\r\n", "\n")
	var here := section_in(path, what[1])
	# Without a controller now, the one of the last time.
	var device: String = SpeedUp.dolphin_pad(pad) if pad != "" else here.get("Device", "")
	var next := {}
	var noted := {}
	for key: String in values:
		if key != "Device":
			next[key] = _named(values[key], device)
			noted[key] = _common(values[key])
	if device != "":
		next["Device"] = device
	var rest := ""
	var is_ours := false
	for line in before.split("\n", false):
		if line.begins_with("["):
			is_ours = line.strip_edges() == "[%s]" % what[1]
		if not is_ours:
			rest += line + "\n"
	var text := _text(what[1], next) + rest
	if text != before:
		EmulatorFiles.write(path, text)
	_add_note(dir, what[1], noted)
