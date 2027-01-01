class_name SetupAccents
extends SetupTiles
## The accent colours in a row. The player's own mix is there only when it is in
## use: mixing one is in the settings.


func _init(id_: String, at_: Rect2) -> void:
	super(id_)
	at_once = true
	position = at_.position
	size = at_.size
	var names: Array = Themes.ACCENTS.keys()
	if Themes.read("accent") == Themes.CUSTOM:
		names.append(Themes.CUSTOM)
	var wide := minf(AccentLayer.DOT + 18, at_.size.x / names.size())
	for name_: String in names:
		var d := AccentLayer.Dot.new()
		d.custom_minimum_size = Vector2.ZERO
		d.across = minf(AccentLayer.DOT, wide - 18)
		d.size = Vector2(wide, at_.size.y)
		d.position.x = items.size() * wide
		add(name_, d)
	be_on(_now())


static func _now() -> String:
	var a: String = Themes.read("accent")
	return a if Themes.ACCENTS.has(a) or a == Themes.CUSTOM else Themes.ACCENTS.keys()[0]


func come_in(_from: Rect2, _way: Vector2i) -> void:
	be_on(_now())


func press(_by := 1) -> void:
	if item() != _now():
		Themes.write("accent", item())


func does() -> String:
	return "" if item() == _now() else "Use this"


## Like any row: a ring round one dot alone is easy to miss.
func _draw() -> void:
	if is_here:
		draw_style_box(Look.row_box(true), Rect2(Vector2(-6, -3), size + Vector2(12, 6)))


func mark() -> void:
	queue_redraw()
	for i in faces.size():
		var is_own := items[i] == Themes.CUSTOM
		var color: Color = Themes.custom() if is_own else Themes.ACCENTS[items[i]][1 if Look.c.bg.get_luminance() < 0.5 else 0]
		(faces[i] as AccentLayer.Dot).show_as(color, items[i] == _now() or (is_here and i == at), is_here and i == at, is_own)
