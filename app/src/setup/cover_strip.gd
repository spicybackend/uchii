class_name CoverStrip
extends Control
## The first of the player's games in a row: proof that they were found.

const TILE := 105.5
const GAP := 13.0
const MOST := 14

var _art: Art
var _pictures := {}


func _init(games: Array[Game], art: Art, wide: float) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_art = art
	size = Vector2(wide, TILE)
	# As many as fill the line, each a little wider or narrower for that.
	var n := roundi((wide + GAP) / (TILE + GAP))
	var side := (wide + GAP) / n - GAP
	for i in mini(n, games.size()):
		var t := _tile(games[i], side)
		t.position.x = i * (side + GAP)
		add_child(t)
	art.loaded.connect(_came)


static func look(games: Array[Game]) -> Array:
	return games.slice(0, MOST).map(func(g: Game) -> Array: return [g.key(), g.square, g.cover, g.hero])


func _tile(g: Game, side: float) -> Control:
	var back := Panel.new()
	back.mouse_filter = MOUSE_FILTER_IGNORE
	back.size = Vector2.ONE * side
	back.add_theme_stylebox_override("panel", Look.box(SystemPicture.tint(g.id) if g.is_system() else Look.c.panel, 20, 8))
	if g.is_system() and g.square == "":
		var shape := SystemPicture.new(g.id)
		shape.size = back.size
		back.add_child(shape)
		return back
	var name_ := Look.label(g.title, 14)
	name_.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_.clip_text = true
	name_.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_.position = Vector2.ONE * 8
	name_.size = back.size - Vector2.ONE * 16
	back.add_child(name_)
	var picture := RoundedPicture.new(20.0)
	picture.size = back.size
	picture.texture = _art.want("tile", g)
	name_.visible = picture.texture == null
	back.add_child(picture)
	_pictures["tile/" + g.key()] = [picture, name_]
	return back


func _came(id: String, texture: Texture2D) -> void:
	if texture and _pictures.has(id):
		_pictures[id][0].texture = texture
		_pictures[id][1].visible = false
