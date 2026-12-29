class_name ProgressRing
extends Control
## A ring that fills, or turns while nobody knows how far it is.

## 0 to 1, or below 0 to turn.
var value := -1.0:
	set(to):
		value = to
		set_process(true)

var _drawn := 0.0
var _turn := 0.0


func _init(size_: float, at := -1.0) -> void:
	custom_minimum_size = Vector2(size_, size_)
	size = custom_minimum_size
	size_flags_vertical = SIZE_SHRINK_CENTER
	mouse_filter = MOUSE_FILTER_IGNORE
	value = at
	_drawn = maxf(at, 0.0)


func _process(delta: float) -> void:
	if value < 0.0:
		_turn = fmod(_turn + delta * 5.0, TAU)
	else:
		_drawn = lerpf(_drawn, value, 1.0 - exp(-10.0 * delta))
		if absf(_drawn - value) < 0.002:
			_drawn = value
			set_process(false)
	queue_redraw()


func _draw() -> void:
	var thick := size.x * 0.15
	var r := (size.x - thick) / 2 - 0.5
	var mid := size / 2
	draw_arc(mid, r, 0.0, TAU, 48, Look.c.well, thick, true)
	var from := _turn - PI / 2
	var sweep := TAU * (_drawn if value >= 0.0 else 0.28)
	if sweep <= 0.01:
		return
	draw_arc(mid, r, from, from + sweep, 48, Look.c.accent, thick, true)
	for end: float in [from, from + sweep]:
		draw_circle(mid + Vector2.from_angle(end) * r, thick / 2, Look.c.accent, true, -1.0, true)


## A turning ring on a small plate, in the corner of a tile whose picture is on
## its way.
static func on_tile(tall: float) -> Control:
	var wide := clampf(tall * 0.2, 26.0, 40.0)
	var plate := _plate(wide)
	plate.position = Vector2(tall * 0.08, tall * 0.92 - wide)
	return plate


## A bigger one in the middle, for the one picture the player waits for.
static func in_middle(tall: float) -> Control:
	var plate := _plate(clampf(tall * 0.4, 48.0, 76.0))
	plate.set_anchors_and_offsets_preset(PRESET_CENTER, PRESET_MODE_KEEP_SIZE)
	return plate


## It waits a moment, so that a quick one does not flash.
static func _plate(wide: float) -> Control:
	var plate := Panel.new()
	plate.name = "Loader"
	plate.mouse_filter = MOUSE_FILTER_IGNORE
	plate.add_theme_stylebox_override("panel", Look.box(Look.c.panel, wide / 2))
	plate.size = Vector2(wide, wide)
	var ring := ProgressRing.new(wide * 0.62)
	ring.position = Vector2.ONE * wide * 0.19
	plate.add_child(ring)
	plate.modulate.a = 0.0
	plate.ready.connect(func() -> void: plate.create_tween().tween_property(plate, "modulate:a", 1.0, 0.2).set_delay(0.15))
	return plate
