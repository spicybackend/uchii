class_name SystemPicture
extends Control
## A system's own picture: a plain shape and its name in text. The shapes are
## ours and stand for a kind of machine, never for a maker's logo.

const KIND := {
	"gb": "hand", "gbc": "hand", "gba": "hand", "nds": "fold", "n3ds": "fold", "psp": "hand", "gamegear": "hand", "switch": "hand",
	"gc": "disc", "wii": "disc", "wiiu": "disc", "psx": "disc", "ps2": "disc", "ps3": "disc", "segacd": "disc", "saturn": "disc", "dreamcast": "disc",
	"arcade": "cabinet", "mame": "cabinet", "neogeo": "cabinet",
}

var system := ""
var _named: bool
var _count: int


## `named`: with the name below the shape. `count`: and how many games.
func _init(id: String, named := true, count := 0) -> void:
	system = id
	_named = named
	_count = count
	mouse_filter = MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


static func tint(id: String) -> Color:
	var t: Color = Look.c.tints[RomSystems.ALL[id].tint]
	return t if RomSystems.ALL[id].tint != "plain" else Look.c.well


func _draw() -> void:
	var text := 0.0
	if _named:
		var font := Look.font(900)
		var big := clampi(int(size.y * 0.15), 11, 40)
		var name_: String = RomSystems.ALL[system].short
		while big > 9 and font.get_string_size(name_, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x > size.x * 0.86:
			big -= 1
		text = size.y * 0.3
		draw_string(font, Vector2(0, size.y * (0.83 if _count > 0 and size.y > 100 else 0.86)), name_, HORIZONTAL_ALIGNMENT_CENTER, size.x, big, Look.c.text)
		if _count > 0 and size.y > 100:
			draw_string(Look.font(700), Vector2(0, size.y * 0.93), "1 game" if _count == 1 else "%d games" % _count, HORIZONTAL_ALIGNMENT_CENTER, size.x, clampi(int(size.y * 0.09), 11, 22), Look.c.muted)
	var side := minf(size.x, size.y - text) * (0.72 if _named else 0.86)
	var at := Vector2((size.x - side) / 2, (size.y - text - side) / 2 + size.y * 0.03)
	draw_set_transform(at, 0.0, Vector2.ONE * side / 100.0)
	match KIND.get(system, "cartridge"):
		"hand": _hand()
		"fold": _fold()
		"disc": _disc()
		"cabinet": _cabinet()
		_: _cartridge()


## All shapes are drawn on a square of 100.
func _part(r: Rect2, color: Color, radius: float) -> void:
	draw_style_box(Look.box(color, radius), r)


func _ink() -> Color:
	return Look.c.accent


func _paper() -> Color:
	return Look.c.panel


func _dark() -> Color:
	return Color(Look.c.text, 0.82)


func _cartridge() -> void:
	_part(Rect2(14, 12, 72, 76), _ink(), 10)
	_part(Rect2(24, 22, 52, 38), _paper(), 6)
	for i in 5:
		_part(Rect2(26 + i * 10.4, 74, 6, 14), _dark(), 2)


func _hand() -> void:
	_part(Rect2(4, 24, 92, 52), _ink(), 18)
	_part(Rect2(28, 32, 44, 36), _dark(), 5)
	_cross(Vector2(16, 50), 12)
	draw_circle(Vector2(82, 44), 4.5, _paper(), true, -1.0, true)
	draw_circle(Vector2(82, 57), 4.5, _paper(), true, -1.0, true)


func _fold() -> void:
	_part(Rect2(12, 8, 76, 40), _ink(), 9)
	_part(Rect2(26, 14, 48, 28), _dark(), 4)
	_part(Rect2(12, 51, 76, 40), _ink(), 9)
	_part(Rect2(31, 57, 38, 28), _dark(), 4)
	_cross(Vector2(21.5, 71), 10)
	draw_circle(Vector2(78.5, 66), 3.5, _paper(), true, -1.0, true)
	draw_circle(Vector2(78.5, 76), 3.5, _paper(), true, -1.0, true)


func _disc() -> void:
	draw_circle(Vector2(50, 50), 42, _ink(), true, -1.0, true)
	draw_arc(Vector2(50, 50), 31, -0.5, 0.9, 24, Color(_paper(), 0.75), 5, true)
	draw_arc(Vector2(50, 50), 31, PI - 0.5, PI + 0.9, 24, Color(_paper(), 0.75), 5, true)
	draw_circle(Vector2(50, 50), 15, _paper(), true, -1.0, true)
	draw_circle(Vector2(50, 50), 6, _dark(), true, -1.0, true)


func _cabinet() -> void:
	_part(Rect2(20, 6, 60, 88), _ink(), 9)
	_part(Rect2(27, 12, 46, 8), _paper(), 4)
	_part(Rect2(28, 26, 44, 30), _dark(), 4)
	_part(Rect2(14, 60, 72, 14), _paper(), 6)
	draw_circle(Vector2(32, 62), 6, _dark(), true, -1.0, true)
	draw_circle(Vector2(56, 67), 3.5, _dark(), true, -1.0, true)
	draw_circle(Vector2(68, 67), 3.5, _dark(), true, -1.0, true)


func _cross(at: Vector2, wide: float) -> void:
	var thin := wide * 0.36
	draw_rect(Rect2(at - Vector2(wide, thin) / 2, Vector2(wide, thin)), _paper())
	draw_rect(Rect2(at - Vector2(thin, wide) / 2, Vector2(thin, wide)), _paper())
