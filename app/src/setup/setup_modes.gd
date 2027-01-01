class_name SetupModes
extends SetupTiles
## Light, dark or by time, as three small home screens.

const GAP := 8.0
const GROUND := [Look.LIGHT, Look.DARK]


func _init(id_: String, at_: Rect2) -> void:
	super(id_)
	at_once = true
	position = at_.position
	size = at_.size
	var wide := (at_.size.x - GAP * 2) / 3
	for mode: String in SetupWords.MODES:
		var f := Face.new(mode)
		f.size = Vector2(wide, at_.size.y)
		f.position.x = items.size() * (wide + GAP)
		add(mode, f)
	be_on(Themes.read("mode"))


func come_in(_from: Rect2, _way: Vector2i) -> void:
	be_on(Themes.read("mode"))


func press(_by := 1) -> void:
	if item() != Themes.read("mode"):
		Themes.write("mode", item())


func does() -> String:
	return "" if item() == Themes.read("mode") else "Use this"


func mark() -> void:
	for i in faces.size():
		(faces[i] as Face).show_as(items[i] == Themes.read("mode"), is_here and i == at)


class Face:
	extends Control
	const NAME := 34.0
	const EDGE := 9.0
	var _mode: String
	var _on := false
	var _here := false
	var _name := HBoxContainer.new()

	func _init(mode: String) -> void:
		_mode = mode
		_name.alignment = BoxContainer.ALIGNMENT_CENTER
		_name.add_theme_constant_override("separation", 6)
		_name.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(_name)

	func _ready() -> void:
		_name.position = Vector2(0, size.y - NAME)
		_name.size = Vector2(size.x, NAME - 4)

	func show_as(on: bool, here: bool) -> void:
		_on = on
		_here = here
		for n in _name.get_children():
			_name.remove_child(n)
			n.queue_free()
		if on:
			_name.add_child(Look.icon("check-circle", 18))
		_name.add_child(Look.label(SetupWords.MODES[_mode], 16))
		queue_redraw()

	func _draw() -> void:
		if _on or _here:
			var b := Look.box(Look.c.well, 22)
			if _here:
				b.border_color = Look.c.line
				b.set_border_width_all(4)
			draw_style_box(b, Rect2(Vector2.ZERO, size))
		var shot := Rect2(EDGE, EDGE, size.x - EDGE * 2, size.y - EDGE - NAME)
		match _mode:
			"light": _home(shot, Look.LIGHT, 15)
			"dark": _home(shot, Look.DARK, 15)
			_:
				var half := Vector2(shot.size.x / 2, shot.size.y)
				_home(Rect2(shot.position, half), Look.LIGHT, 9)
				_home(Rect2(shot.position + Vector2(half.x, 0), half), Look.DARK, 6)

	## A banner and a row of tiles. `round_`: which corners are at the outside,
	## 1 and 8 on the left, 2 and 4 on the right.
	func _home(r: Rect2, colours: Dictionary, round_: int) -> void:
		draw_style_box(_cut(colours.bg, 14, round_), r)
		var left := 8.0 if round_ & 1 else 0.0
		var right := 8.0 if round_ & 2 else 0.0
		var banner := Rect2(r.position + Vector2(left, 8), Vector2(r.size.x - left - right, r.size.y * 0.42))
		draw_style_box(_cut(_accent(colours == Look.DARK), 7, round_), banner)
		var n := 4 if round_ == 15 else 2
		var wide := (r.size.x - left - right - (0 if round_ == 15 else 3)) / n
		for i in n:
			var x := r.position.x + left + (3 if round_ == 6 else 0) + i * wide
			draw_style_box(Look.box(colours.well if colours == Look.DARK else colours.panel, 5), Rect2(x, banner.end.y + 7, wide - 5 if round_ != 15 or i < n - 1 else wide, maxf(4, r.end.y - banner.end.y - 15)))

	static func _accent(dark: bool) -> Color:
		var a: Variant = Themes.read("accent")
		if a is String and Themes.ACCENTS.has(a):
			return Themes.ACCENTS[a][1 if dark else 0]
		return Themes.visible_on(Themes.custom(), (Look.DARK if dark else Look.LIGHT).bg)

	static func _cut(color: Color, radius: int, round_: int) -> StyleBoxFlat:
		var b := Look.box(color, 0)
		b.corner_radius_top_left = radius if round_ & 1 else 0
		b.corner_radius_top_right = radius if round_ & 2 else 0
		b.corner_radius_bottom_right = radius if round_ & 4 else 0
		b.corner_radius_bottom_left = radius if round_ & 8 else 0
		return b
