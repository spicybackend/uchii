class_name Trailers
extends Node
## Short silent trailers for Steam games, from Steam's own store. No key
## needed. Each is fetched once, when the player first stays on its game.

signal ready_to_play(game: Game, file: String)

const DIR := "user://trailers"
const API := "https://store.steampowered.com/api/appdetails?filters=basic,movies&l=english&appids="
## Twelve pieces of three seconds, about 6 MB.
const PIECES := 12
const KEEP := 60
const WIDTH := "854x480"

var web: Web
var _wanted: Game
var _working := ""


## False where this build cannot show videos.
static func can_play() -> bool:
	return ClassDB.class_exists("FFmpegVideoStream")


func want(g: Game) -> void:
	_wanted = g
	if g.store != "steam" or not g.id.is_valid_int():
		return
	var file := "%s/%s.mp4" % [DIR, g.id]
	if FileAccess.file_exists(file):
		ready_to_play.emit(g, file)
	elif not FileAccess.file_exists(file + ".none") and _working == "":
		_working = g.key()
		_find(g, file)


func forget() -> void:
	_wanted = null


## Goes on with the game the player is on by now, if that is another one.
func _free() -> void:
	var was := _working
	_working = ""
	if _wanted and _wanted.key() != was:
		want.call_deferred(_wanted)


func _find(g: Game, file: String) -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	web.ask(API + g.id, PackedStringArray(), func(code: int, json: Variant) -> void:
		var list := playlist(json, g.id)
		if list == "":
			if code == 200:
				FileAccess.open(file + ".none", FileAccess.WRITE)
			_free()
			return
		var base := list.get_slice("?", 0).get_base_dir() + "/"
		_text(list, func(master: String) -> void:
			var video := variant(master)
			_text(base + video, func(index: String) -> void:
				var parts := pieces(index)
				if video == "" or parts.size() < 2:
					_free()
					return
				_join(g, file, base, parts, PackedByteArray()))))


## The address of the main trailer's playlist, only from Steam's own servers.
static func playlist(json: Variant, id: String) -> String:
	var app: Variant = json.get(id) if json is Dictionary else null
	var data: Variant = app.get("data") if app is Dictionary else null
	var movies: Variant = data.get("movies") if data is Dictionary else null
	var out := ""
	for m: Variant in movies if movies is Array else []:
		var url: Variant = m.get("hls_h264") if m is Dictionary else null
		if url is String and url.begins_with("https://") and url.get_slice("/", 2).ends_with(".steamstatic.com") and (out == "" or m.get("highlight") == true):
			out = url
			if m.get("highlight") == true:
				break
	return out


static func variant(master: String) -> String:
	var lines := master.split("\n")
	var out := ""
	for i in lines.size() - 1:
		if lines[i].begins_with("#EXT-X-STREAM-INF") and _plain(lines[i + 1]):
			if out == "" or lines[i].contains(WIDTH):
				out = lines[i + 1].strip_edges()
	return out


## The start piece and the first few of the rest.
static func pieces(index: String) -> Array[String]:
	var out: Array[String] = []
	for line in index.split("\n"):
		if line.begins_with("#EXT-X-MAP:URI="):
			out.append(line.get_slice("\"", 1))
		elif not line.begins_with("#") and _plain(line) and out.size() <= PIECES:
			out.append(line.strip_edges())
	return out if out.all(_plain) else [] as Array[String]


static func _plain(name_: String) -> bool:
	return name_.strip_edges() != "" and not name_.contains("..") and not name_.contains(":")


func _text(url: String, done: Callable) -> void:
	web.fetch(url, func(code: int, body: PackedByteArray) -> void:
		if code == 200:
			done.call(body.get_string_from_utf8())
		else:
			_free())


func _join(g: Game, file: String, base: String, parts: Array[String], so_far: PackedByteArray) -> void:
	if parts.is_empty():
		var f := FileAccess.open(file, FileAccess.WRITE)
		if f:
			f.store_buffer(so_far)
			f.close()
		_tidy()
		_free()
		if f and _wanted and _wanted.key() == g.key():
			ready_to_play.emit(g, file)
		return
	web.fetch(base + parts[0], func(code: int, body: PackedByteArray) -> void:
		if code != 200:
			_free()
			return
		so_far.append_array(body)
		_join(g, file, base, parts.slice(1), so_far))


## The oldest go when there are many.
func _tidy() -> void:
	var files := Array(DirAccess.get_files_at(DIR)).filter(func(f: String) -> bool: return f.ends_with(".mp4"))
	files.sort_custom(func(a: String, b: String) -> bool: return FileAccess.get_modified_time(DIR + "/" + a) > FileAccess.get_modified_time(DIR + "/" + b))
	for f: String in files.slice(KEEP):
		DirAccess.remove_absolute(DIR + "/" + f)
