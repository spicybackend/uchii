class_name StoreFiles
## Reads what other launchers keep on this computer. It never writes there,
## and takes nothing in their files for granted.

## No file of theirs should be larger. One that is would only slow Uchii down.
const MOST := 32 << 20
## What to ask Epic's server for, as it makes any size: the originals are huge.
const COVER := "w=900&h=1200"
const HERO := "w=1920&h=1080"


static func json(path: String) -> Dictionary:
	var d: Variant = parse(whole(path))
	return d if d is Dictionary else {}


## Null for a file that is broken or only half written. Quietly: that is no
## mistake of ours.
static func parse(from: String) -> Variant:
	var j := JSON.new()
	return j.data if from != "" and j.parse(from) == OK else null


static func whole(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ) if FileAccess.file_exists(path) else null
	return "" if f == null or f.get_length() > MOST else f.get_buffer(f.get_length()).get_string_from_utf8().trim_prefix("\ufeff")


## The last whole lines of a file that only ever grows, at most `most` bytes.
static func last_lines(path: String, most := MOST) -> PackedStringArray:
	var f := FileAccess.open(path, FileAccess.READ) if FileAccess.file_exists(path) else null
	if f == null:
		return PackedStringArray()
	var skip := maxi(0, f.get_length() - most)
	f.seek(skip)
	var bytes := f.get_buffer(f.get_length() - skip)
	if skip > 0:
		# The first one has lost its start.
		bytes = bytes.slice(bytes.find(10) + 1)
	return bytes.get_string_from_utf8().split("\n", false)


static func text(d: Dictionary, key: String) -> String:
	return d[key] if d.get(key) is String else ""


static func yes(d: Dictionary, key: String) -> bool:
	return d.get(key) is bool and d[key]


## The first that says something.
static func pick(from: Array) -> String:
	for s: String in from:
		if s != "":
			return s
	return ""


## Notes where to fetch a picture of `g`, in `size` if it comes from Epic.
static func art_url(g: Game, part: String, from: String, size: String) -> void:
	if from.begins_with("https://"):
		var sized := size != "" and from.contains("epicgames.com") and not from.contains("?")
		g.art_urls[part] = from + ("?" + size + "&resize=1" if sized else "")
