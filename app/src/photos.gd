class_name Photos
extends Node
## One picture at a time for the photo frame: the player's own Steam
## screenshots or, until there are any, screenshots from the store.

signal changed

const API := "https://store.steampowered.com/api/appdetails?filters=basic,screenshots&l=english&appids="

var web: Web
## `{ file, title }`, or empty.
var now := {}

var _own: Array = []
var _games: Array[Game] = []
var _shots := {}


## `own`: `[file, app id]` each.
func use(own: Array, games: Array[Game]) -> void:
	_own = own
	_games = games


func next() -> void:
	if not _own.is_empty():
		var one: Array = _own.pick_random()
		var title := ""
		for g in _games:
			if g.store == "steam" and g.id == one[1]:
				title = g.plain_title()
		_show(one[0], title)
		return
	var steam := _games.filter(func(g: Game) -> bool: return g.store == "steam")
	if steam.is_empty():
		return
	var g: Game = steam.pick_random()
	if _shots.has(g.id):
		_from_store(g)
		return
	web.ask(API + g.id, PackedStringArray(), func(code: int, json: Variant) -> void:
		if code == 200:
			_shots[g.id] = read(json, g.id)
			_from_store(g))


func _from_store(g: Game) -> void:
	if _shots[g.id].is_empty():
		return
	var url: String = _shots[g.id].pick_random()
	web.picture(url, "user://art/photos/%s.jpg" % url.md5_text(), func(file: String) -> void:
		if file != "":
			_show(file, g.plain_title()))


func _show(file: String, title: String) -> void:
	now = {"file": file, "title": title}
	changed.emit()


static func read(json: Variant, id: String) -> Array:
	var app: Variant = json.get(id) if json is Dictionary else null
	var data: Variant = app.get("data") if app is Dictionary else null
	var list: Variant = data.get("screenshots") if data is Dictionary else null
	var out := []
	for one: Variant in list if list is Array else []:
		var url: Variant = one.get("path_full") if one is Dictionary else null
		if url is String and url.begins_with("https://") and url.get_slice("/", 2).ends_with(".steamstatic.com") and out.size() < 6:
			out.append(url)
	return out
