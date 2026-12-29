class_name RomNames
## Makes a readable title from a file name.

const ARCADE := "res://roms/arcade_names.txt.gz"
## File names that say nothing about the game.
const EMPTY: Array[String] = ["game", "disc", "disk", "disc1", "image", "track01", "eboot", "default", "main", "boot", "rom"]

static var _tags := RegEx.create_from_string("[(\\[{]([^()\\[\\]{}]*)[)\\]}]")
static var _serial := RegEx.create_from_string("^[A-Za-z]{4}[-_ ]?[0-9]{3}[.]?[0-9]{2}$")
static var _serial_first := RegEx.create_from_string("^[A-Z]{4}_[0-9]{3}\\.[0-9]{2}\\.(.+)$")
static var _the := RegEx.create_from_string("^(.+?), (The|A|An|Le|La|Les|Der|Die|Das|El|Los)\\b(.*)$")
static var _switch_id := RegEx.create_from_string("(?i)\\[(0[0-9a-f]{15})\\]")
static var _extra := RegEx.create_from_string("(?i)[(\\[](update|upd|dlc|patch)\\b[^)\\]]*[)\\]]")
static var _spaces := RegEx.create_from_string("\\s+")
static var _arcade := {}
static var _lock := Mutex.new()


## The title for the game in `path`. `folder`: the name of a folder that holds
## only this game, or "".
static func title_of(path: String, folder: String) -> String:
	var stem := path.get_file().get_basename() if path.get_extension() != "" else path.get_file()
	var title := clean(stem)
	if folder != "" and (says_nothing(title) or (stem.length() == 6 and folder.contains(stem))):
		title = clean(folder)
	return title


## Whether a name is only a serial number, or a word like "disc".
static func says_nothing(title: String) -> bool:
	return title.to_lower() in EMPTY or _serial.search(title) != null


static func clean(stem: String) -> String:
	var text := stem
	var m := _serial_first.search(text)
	if m:
		text = m.get_string(1)
	text = _tags.sub(text, "", true)
	if not text.strip_edges().contains(" "):
		text = text.replace("_", " ")
	text = _spaces.sub(text, " ", true).strip_edges()
	m = _the.search(text)
	if m:
		text = "%s %s%s" % [m.get_string(2), m.get_string(1), m.get_string(3)]
	return text if text != "" else stem


## What stands between brackets: region, disc, version.
static func tags(stem: String) -> Array[String]:
	var out: Array[String] = []
	for m in _tags.search_all(stem):
		out.append(m.get_string(1).strip_edges())
	return out


## An update or an add-on, which is no game by itself. The number of a Switch
## game ends in 000 with an even digit before it.
static func is_extra(stem: String) -> bool:
	var id := _switch_id.search(stem)
	if id:
		return id.get_string(1).right(4).hex_to_int() & 0x1FFF != 0
	return _extra.search(stem) != null


## The full name of an arcade game, "" for a file that is only a part of
## others, or null when the lists do not know it.
static func arcade(short: String) -> Variant:
	_lock.lock()
	if _arcade.is_empty():
		var packed := FileAccess.get_file_as_bytes(ARCADE)
		for line in packed.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP).get_string_from_utf8().split("\n", false):
			var tab := line.find("\t")
			_arcade[line.left(tab)] = line.substr(tab + 1)
	_lock.unlock()
	return _arcade.get(short.to_lower())


## Gives games of one system that would show the same title what sets them
## apart: the region, the disc, or else the whole file name.
static func tell_apart(games: Array[Game]) -> void:
	var same := {}
	for g in games:
		var k := g.system + "/" + g.title.to_lower()
		if not same.has(k):
			same[k] = []
		same[k].append(g)
	for group: Array in same.values():
		if group.size() < 2:
			continue
		var all := group.map(func(g: Game) -> Array: return tags(_full_name(g)))
		var used := {}
		for i in group.size():
			var own: Array = all[i].filter(func(tag: String) -> bool: return not all.all(func(other: Array) -> bool: return tag in other))
			var title: String = group[i].title + (" (%s)" % ", ".join(own) if not own.is_empty() else "")
			if used.has(title):
				title = group[i].file().get_file()
			used[title] = true
			group[i].title = title


static func _full_name(g: Game) -> String:
	var stem := g.file().get_file().get_basename()
	return g.file().get_base_dir().get_file() + " " + stem if says_nothing(clean(stem)) else stem
