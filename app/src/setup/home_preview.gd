class_name HomePreview
extends SubViewportContainer
## The player's own home screen, small: the real one, drawn with what is chosen
## now. Nobody can use it, and it is only drawn when something on it moves.

const TALL := 800.0
const ROUND := 30.0

var _port := SubViewport.new()
var _wide: Vector2


## `parts`: see SetupDesk.home. They are this picture's from now on.
func _init(parts: Array, wide: Vector2) -> void:
	stretch = false
	mouse_filter = MOUSE_FILTER_IGNORE
	_port.gui_disable_input = true
	_port.disable_3d = true
	_port.transparent_bg = true
	_port.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_port.size_2d_override_stretch = true
	# First, as this is never smaller than its picture.
	_port.size = Vector2i(wide)
	add_child(_port)
	_wide = wide
	size = wide
	var whole := Vector2(roundf(TALL * wide.x / wide.y), TALL)
	_port.size_2d_override = Vector2i(whole)
	var ground := Panel.new()
	ground.add_theme_stylebox_override("panel", Look.box(Look.c.bg, ROUND * TALL / wide.y))
	ground.size = whole
	_port.add_child(ground)
	for p: Control in parts:
		_port.add_child(p)
	for p: Control in parts:
		if p is PocketBanner:
			p.position = Vector2(24, 24)
			p.size = Vector2(whole.x - 48, 372)
		elif p is PocketGrid:
			p.position = Vector2(0, 416)
			p.size = Vector2(whole.x, TALL - 416 - 82)
			p.rebuild()
			p.focus(Vector2i.ZERO)
			p.rebuild()
		elif p is StatusPill:
			p.corner = Vector2(whole.x - 44, 44)
		else:
			p.position = Vector2(36, TALL - 64)
			p.size = Vector2(whole.x - 72, 44)


func _ready() -> void:
	# As sharp as the screen is, not as the points of a page are.
	var sharp := get_viewport().get_screen_transform().get_scale().x
	_port.size = Vector2i((_wide * sharp).ceil())
	size = _port.size
	scale = _wide / Vector2(_port.size)
	var edge := Panel.new()
	var b := Look.box(Look.c.well, ROUND + 2)
	b.draw_center = false
	b.border_color = Look.c.well
	b.set_border_width_all(3)
	edge.add_theme_stylebox_override("panel", b)
	edge.mouse_filter = MOUSE_FILTER_IGNORE
	edge.scale = Vector2.ONE / scale
	edge.position = -Vector2.ONE * 3 / scale
	edge.size = _wide + Vector2.ONE * 6
	add_child(edge)
