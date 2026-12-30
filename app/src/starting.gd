class_name Starting
extends Control
## What shows while Steam, or another program, starts a game.

signal cancelled

var _line: Label
var _back: Label


func _init(g: Game, art: Art) -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and not e.pressed:
			cancelled.emit())
	var dark := ColorRect.new()
	dark.color = Color("#120E14")
	dark.set_anchors_preset(PRESET_FULL_RECT)
	dark.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(dark)
	var hero := art.want("hero", g)
	if hero:
		var t := TextureRect.new()
		t.texture = hero
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		t.set_anchors_preset(PRESET_FULL_RECT)
		t.modulate = Color(1, 1, 1, 0.42)
		t.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(t)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(PRESET_FULL_RECT)
	middle.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(middle)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 26)
	middle.add_child(column)
	var logo := art.want("logo", g) if g.logo != "" else null
	if logo:
		var l := TextureRect.new()
		l.texture = logo
		l.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		l.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		l.custom_minimum_size = Vector2(520, 220)
		column.add_child(l)
	else:
		var name_label := Look.label(g.title, 48, 900, Color.WHITE)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(name_label)
	var line := Look.label("Starting in " + g.starts_in(), 24, 800, Color.WHITE)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line = line
	column.add_child(line)
	var hint := HBoxContainer.new()
	hint.alignment = BoxContainer.ALIGNMENT_CENTER
	hint.add_theme_constant_override("separation", 10)
	hint.add_child(Look.glyph(Pad.glyph("back"), Color.WHITE, Color("#120E14")))
	_back = Look.label("Back to Uchii", 18, 700, Color(1, 1, 1, 0.85))
	hint.add_child(_back)
	column.add_child(hint)
	modulate.a = 0.0
	ready.connect(func() -> void:
		create_tween().tween_property(self, "modulate:a", 1.0, 0.18)
		# Breathes, so a slow start does not look like a freeze.
		var t := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		t.tween_property(line, "modulate:a", 0.45, 0.8)
		t.tween_property(line, "modulate:a", 1.0, 0.8))


## What going back does now: "" for leaving.
func offer(text := "") -> void:
	_back.text = text if text != "" else "Back to Uchii"


## Another line than "Starting in ...".
func say(text: String) -> void:
	_line.text = text
