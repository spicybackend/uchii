class_name Pcsx2Pads
## PCSX2 numbers its controllers, and the settings for a pad name one number.
## On a handheld Steam makes the controller anew after sleep, and it can come
## back as the second one. Then the game hears no button at all and looks frozen.
## So every button is given for the first few numbers, whichever it has.
##
## Not when the player set up a second pad: then each number is somebody.

const NUMBERS := [0, 1, 2, 3]
const PARTS := ["[Pad1]", "[Hotkeys]"]


## Back to one line for each button, so that the rest of Uchii can read and
## change them as usual.
static func fold(file: String) -> void:
	_change(file, func(lines: Array) -> Array:
		var numbers := _numbers(lines)
		var keep := _first_free(file)
		# Settings that name one number are the player's, or from before this.
		if numbers.size() < 2 and _has_second(file):
			return lines
		return _each(lines, [keep]))


static func spread(file: String) -> void:
	if not _has_second(file):
		_change(file, func(lines: Array) -> Array: return _each(lines, NUMBERS))


static func _has_second(file: String) -> bool:
	# Read once: a file that somebody holds takes half a second each time.
	var all: Variant = EmulatorFiles.text(file)
	var at := ""
	for line: String in all.split("\n") if all != null else PackedStringArray():
		if line.begins_with("["):
			at = line.strip_edges()
		elif at.begins_with("[Pad") and at != "[Pad1]" and line.get_slice("=", 0).strip_edges() == "Type" and line.get_slice("=", 1).strip_edges() not in ["", "None"]:
			return true
	return false


## The lowest number no other pad listens to.
static func _first_free(file: String) -> int:
	var taken := {}
	var at := ""
	for line in FileAccess.get_file_as_string(file).split("\n") if FileAccess.file_exists(file) else PackedStringArray():
		if line.begins_with("["):
			at = line.strip_edges()
		elif at.begins_with("[Pad") and at != "[Pad1]":
			taken.merge(_numbers([line]))
	for n: int in NUMBERS:
		if not taken.has(n):
			return n
	return 0


static func _name() -> RegEx:
	return RegEx.create_from_string("SDL-([0-9]+)/")


static func _numbers(lines: Array) -> Dictionary:
	var out := {}
	for line: String in lines:
		for m in _name().search_all(line):
			out[int(m.get_string(1))] = true
	return out


## Each line about a controller once for each of these numbers, in its place.
static func _each(lines: Array, numbers: Array) -> Array:
	var out := []
	var done := {}
	for line: String in lines:
		if not _name().search(line):
			out.append(line)
			continue
		var plain := _name().sub(line, "SDL-#/", true).replace(" ", "")
		if done.has(plain):
			continue
		done[plain] = true
		for n: int in numbers:
			out.append(_name().sub(line, "SDL-%d/" % n, true))
	return out


static func _change(file: String, how: Callable) -> void:
	var all: Variant = EmulatorFiles.text(file)
	if all == null or all == "":
		return
	var text: String = all.replace("\r\n", "\n")
	var out := []
	var part := []
	var at := ""
	for line in text.split("\n"):
		if line.begins_with("["):
			out.append_array(how.call(part) if at in PARTS else part)
			part = []
			at = line.strip_edges()
		part.append(line)
	out.append_array(how.call(part) if at in PARTS else part)
	var now := "\n".join(PackedStringArray(out))
	if now != text:
		EmulatorFiles.write(file, now)
