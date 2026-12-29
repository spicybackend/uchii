class_name RoundedPicture
extends TextureRect


func _init(radius := 34.0, rim := 0.0, rim_color := Color.WHITE, shade := 0.0) -> void:
	expand_mode = EXPAND_IGNORE_SIZE
	mouse_filter = MOUSE_FILTER_IGNORE
	cut(self, radius, rim, rim_color, shade)


## Rounds the corners of `on`, which draws one picture over its whole area.
static func cut(on: Control, radius: float, rim := 0.0, rim_color := Color.WHITE, shade := 0.0) -> void:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/rounded.gdshader")
	m.set_shader_parameter("radius", radius)
	m.set_shader_parameter("rim", rim)
	m.set_shader_parameter("rim_color", rim_color)
	m.set_shader_parameter("shade", shade)
	on.material = m
	# Godot reports no resize before the node is on screen, so tell it then too.
	var tell := func() -> void: m.set_shader_parameter("size", on.size)
	on.resized.connect(tell)
	on.ready.connect(tell)
