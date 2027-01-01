class_name StatusPill
extends Control
## The time and the battery, top right. When something goes on, the pill grows
## to the left out of what it was, and back. Its right end never moves; the
## mark rides on the left end, and the words stay still while they come into
## sight.

signal tapped
## The mouse is on it.
signal hovered
## It starts to move: a good time for the full frame rate.
signal moving

const TALL := 46.0
const EDGE := 16.0
const MARK := 26.0
const GAP := 11.0
## How far the ring around it reaches out.
const RING := 8.0

## The player is on it: it has the ring that tiles have.
var chosen := false:
	set(on):
		chosen = on
		_focus.visible = on
## Where its top right corner is.
var corner := Vector2.ZERO:
	set(to):
		corner = to
		_place()

var _now := {"mark": "", "value": 0.0, "text": "", "more": ""}
## How much wider it is than the time and battery need, now.
var _more := 0.0
var _goal := 0.0
var _focus := Panel.new()
var _back := Panel.new()
var _mark: Control
var _ring: ProgressRing
var _sight := Control.new()
## Softens the edge the words come out of, while it moves.
var _mist := TextureRect.new()
var _words: HBoxContainer
var _line := ColorRect.new()
var _right := HBoxContainer.new()
var _clock: Label
var _power := HBoxContainer.new()
var _grow: Tween


func _init() -> void:
	size = Vector2(0, TALL)
	_focus.visible = false
	for n: Control in [_focus, _back, _sight, _line, _right]:
		n.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(n)
	_sight.clip_contents = true
	_mist.mouse_filter = MOUSE_FILTER_IGNORE
	_mist.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sight.add_child(_mist)
	_right.add_theme_constant_override("separation", 10)
	_clock = Look.label("", 18)
	_right.add_child(_clock)
	_power.add_theme_constant_override("separation", 6)
	_right.add_child(_power)
	recolour()
	gui_input.connect(func(e: InputEvent) -> void:
		if Layer.clicked(e):
			tapped.emit())
	Layer.on_hover(self, hovered.emit)


## Takes on the colours of now.
func recolour() -> void:
	_back.add_theme_stylebox_override("panel", Look.box(Look.c.panel, TALL / 2))
	var ring := Look.box(Look.c.panel, TALL / 2 + RING)
	ring.border_color = Look.c.accent
	ring.set_border_width_all(5)
	ring.shadow_color = Color(Look.c.line, 0.35)
	ring.shadow_size = 8
	_focus.add_theme_stylebox_override("panel", ring)
	_line.color = Look.c.well
	var fade := GradientTexture2D.new()
	fade.width = 32
	fade.height = 1
	fade.gradient = Gradient.new()
	fade.gradient.colors = [Look.c.panel, Color(Look.c.panel, 0.0)]
	_mist.texture = fade
	_clock.add_theme_color_override("font_color", Look.c.text)
	for n in _power.get_children():
		if n is Label:
			n.add_theme_color_override("font_color", Look.c.text)
		else:
			n.modulate = Look.c.text
	if _words:
		_words.get_child(0).add_theme_color_override("font_color", Look.c.text)
		_words.get_child(1).add_theme_color_override("font_color", Look.c.muted)
	if _ring:
		_ring.queue_redraw()


## `percent` below 0 when there is no battery. The plug is for a charger that is
## in and has nothing to do, as with a full battery.
func show_status(time: String, percent: int, charging: bool, plugged := false) -> void:
	_clock.text = time
	for n in _power.get_children():
		_power.remove_child(n)
		n.queue_free()
	_power.visible = percent >= 0
	if percent >= 0:
		var level := "battery-charging" if charging else "plug" if plugged else "battery-high" if percent > 60 else "battery-medium" if percent > 20 else "battery-low"
		_power.add_child(Look.icon(level, 26))
		_power.add_child(Look.label("%d%%" % percent, 17))
	_place()


## `what` as Activity.look() gives it.
func show_news(what: Dictionary) -> void:
	var was := _now
	_now = what
	if what.mark != was.mark:
		_change_mark(what.mark)
	if _ring:
		_ring.value = what.value
	if what.text != was.text:
		_change_words()
	elif _words and what.more != was.more:
		_words.get_child(1).text = what.more
	_go_to(_wanted())


func _change_mark(kind: String) -> void:
	if _mark:
		_fade_out(_mark)
	_mark = null
	_ring = null
	match kind:
		"ring":
			_ring = ProgressRing.new(MARK, _now.value)
			_mark = _ring
		"good", "bad", "wait": _mark = badge(kind, MARK)
		"dot":
			_mark = Control.new()
			var dot := Panel.new()
			dot.add_theme_stylebox_override("panel", Look.box(Look.AMBER, 6))
			dot.size = Vector2(12, 12)
			dot.position = Vector2.ONE * (MARK - 12) / 2
			dot.mouse_filter = MOUSE_FILTER_IGNORE
			_mark.add_child(dot)
	if _mark == null:
		return
	_mark.mouse_filter = MOUSE_FILTER_IGNORE
	_mark.size = Vector2(MARK, MARK)
	# Now: the pill may be as wide as it was, and then nothing else moves it.
	_mark.position = Vector2(GAP, (TALL - MARK) / 2)
	_mark.pivot_offset = _mark.size / 2
	add_child(_mark)
	_mark.modulate.a = 0.0
	_mark.scale = Vector2.ONE * 0.4
	if is_inside_tree():
		var t := _mark.create_tween().set_parallel()
		t.tween_property(_mark, "modulate:a", 1.0, 0.2)
		t.tween_property(_mark, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## A round sign for how something ended.
static func badge(kind: String, wide: float) -> Control:
	var p := Panel.new()
	p.custom_minimum_size = Vector2(wide, wide)
	p.size = p.custom_minimum_size
	p.size_flags_vertical = SIZE_SHRINK_CENTER
	p.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", Look.box({"good": Look.GREEN, "bad": Look.AMBER, "question": Look.AMBER}.get(kind, Look.c.well), wide / 2))
	var i := Look.icon({"good": "check", "bad": "warning", "question": "question", "wait": "clock"}.get(kind, "x"), wide * 0.6, Look.c.text if kind in ["stopped", "wait"] else Color("#2B2024"))
	i.position = Vector2.ONE * wide * 0.2
	i.size = Vector2.ONE * wide * 0.6
	p.add_child(i)
	return p


func _change_words() -> void:
	if _words:
		_fade_out(_words)
	_words = null
	if _now.text == "":
		return
	_words = HBoxContainer.new()
	_words.mouse_filter = MOUSE_FILTER_IGNORE
	_words.add_theme_constant_override("separation", 8)
	_words.add_child(Look.label(_now.text, 18))
	_words.add_child(Look.label(_now.more, 18, 700, Look.c.muted))
	_words.get_child(1).visible = _now.more != ""
	_sight.add_child(_words)
	# In front of the words, but not of a menu.
	_sight.move_child(_mist, -1)
	_words.modulate.a = 0.0
	if is_inside_tree():
		_words.create_tween().tween_property(_words, "modulate:a", 1.0, 0.25).set_delay(0.1)


func _fade_out(what: Control) -> void:
	if not is_inside_tree():
		what.queue_free()
		return
	var t := what.create_tween()
	t.tween_property(what, "modulate:a", 0.0, 0.14)
	t.tween_callback(what.queue_free)


## The words are as wide as they will be at their widest, so that the pill
## does not twitch while the numbers count up.
func _words_wide() -> float:
	if _words == null:
		return 0.0
	var out := 0.0
	var font: Font = Look.font(800)
	out += font.get_string_size(_now.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	if _now.more != "":
		var last: String = _now.more.get_slice(" of ", 1)
		var widest: String = "%s of %s" % [last, last] if _now.more.contains(" of ") else "100%" if _now.more.ends_with("%") else _now.more
		out += 8 + maxf(Look.font(700).get_string_size(widest, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x, Look.font(700).get_string_size(_now.more, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x)
	return ceilf(out)


func _wanted() -> float:
	if _now.mark == "":
		return 0.0
	var words := _words_wide()
	return GAP + MARK + (GAP + words if words > 0 else 0.0) + 14 + 2 + 14 - EDGE


func _go_to(to: float) -> void:
	if is_equal_approx(to, _goal):
		return
	_goal = to
	if _grow:
		_grow.kill()
	if not is_inside_tree():
		_set_more(to)
		return
	moving.emit()
	_grow = create_tween().set_ease(Tween.EASE_OUT)
	_grow.set_trans(Tween.TRANS_QUINT if to > _more else Tween.TRANS_CUBIC)
	_grow.tween_method(_set_more, _more, to, 0.6 if to > _more else 0.4)


func _set_more(to: float) -> void:
	_more = to
	_place()


func _place() -> void:
	var right := _right.get_combined_minimum_size().x
	size = Vector2(EDGE * 2 + right + _more, TALL)
	position = corner - Vector2(size.x, 0)
	_back.size = size
	_focus.position = -Vector2.ONE * RING
	_focus.size = size + Vector2.ONE * RING * 2
	_right.size = Vector2(right, TALL)
	_right.position = Vector2(size.x - EDGE - right, 0)
	_line.size = Vector2(2, 20)
	_line.position = Vector2(_right.position.x - 16, (TALL - 20) / 2)
	_line.modulate.a = clampf(_more / 30.0, 0.0, 1.0)
	for n in get_children():
		if n == _mark or (n is Control and n not in [_focus, _back, _sight, _line, _right]):
			n.position = Vector2(GAP, (TALL - MARK) / 2)
	var from := GAP + MARK + GAP
	_sight.position = Vector2(from, 0)
	_sight.size = Vector2(maxf(0.0, _line.position.x - 14 - from), TALL)
	_mist.size = Vector2(minf(36.0, absf(_goal - _more)), TALL)
	_mist.visible = _mist.size.x > 0.5
	for n: Control in _sight.get_children():
		if n == _mist:
			continue
		n.size = Vector2(n.get_combined_minimum_size().x, TALL)
		# The space kept for wider numbers is on the right.
		n.position = Vector2(_sight.size.x - (_words_wide() if n == _words else n.size.x), 0)
