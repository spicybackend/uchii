class_name DayChart
extends Control
## Draws the widget Play calendar. It is drawn once: again only for another
## colour, another size of the screen, or when it lies between two pixels in a
## new way. Scrolling moves it by whole pixels, see PocketGrid.

## White pictures of one square, by its size: whole, and only its edge. Godot
## draws hundreds of the same picture in one go, but not hundreds of rounded
## boxes.
static var _stamps := {}

var _days: PlayDays
var _time := ""
var _form := ""
var _u := 1.0
var _card: Color
var _plan: DayPlan
## Pixels in a point when it was planned, and where in a pixel it was drawn.
var _k := 0.0
var _drawn_at := Vector2.ZERO


func _init(days: PlayDays, time: String, form: String, px: Vector2, u: float, card: Color) -> void:
	_days = days
	_time = time
	_form = form
	size = px
	_u = u
	_card = card
	mouse_filter = MOUSE_FILTER_IGNORE
	set_notify_transform(true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE:
		get_viewport().size_changed.connect(queue_redraw)
	elif what == NOTIFICATION_EXIT_TREE:
		get_viewport().size_changed.disconnect(queue_redraw)
	elif what == NOTIFICATION_TRANSFORM_CHANGED and _plan and not _offset().is_equal_approx(_drawn_at):
		queue_redraw()


## From points of Uchii to pixels of the screen.
func _to_screen() -> Transform2D:
	return get_viewport().get_screen_transform() * get_global_transform_with_canvas()


## How far its corner is from the next whole pixel.
func _offset() -> Vector2:
	var at := _to_screen().origin
	return ((at.round() - at) * 64).round() / 64


func _draw() -> void:
	var k := _to_screen().get_scale().x
	if _plan == null or not is_equal_approx(k, _k):
		_plan = DayPlan.new(_days, _time, _form, size * k, _u, k)
		_k = k
	_drawn_at = _offset()
	# From here on everything is in pixels.
	draw_set_transform(_drawn_at / k, 0, Vector2.ONE / k)
	var shades := DayShades.steps(_card)
	var edge := DayShades.unknown(_card)
	for week in _days.weeks:
		for row in 7:
			var level := _days.level(week, row)
			if level == PlayDays.LATER:
				continue
			var known := level != PlayDays.UNKNOWN
			draw_texture(stamp(_plan.square, known), _plan.at(week, row), shades[level] if known else edge)
	for i in _plan.key.size():
		draw_texture(stamp(_plan.key_square, true), _plan.key[i], shades[i])
	draw_set_transform(_drawn_at / k)
	for w in _plan.words:
		var font := Look.font(w.weight)
		var above := (w.rect.size.y / k - font.get_height(w.size)) / 2 + font.get_ascent(w.size)
		draw_string(font, (w.rect.position + Vector2(0, above * k)).round() / k, w.text, HORIZONTAL_ALIGNMENT_LEFT, -1, w.size, Color(Look.c.text, 0.78 if w.soft else 1.0))


static func stamp(px: int, whole: bool) -> ImageTexture:
	var name_ := Vector2i(px, 1 if whole else 0)
	if not _stamps.has(name_):
		var image := Image.create_empty(px, px, false, Image.FORMAT_RGBA8)
		var r := maxf(1.0, px * 0.26)
		var line := maxf(1.0, px * 0.09)
		for x in px:
			for y in px:
				# How far the middle of this pixel is inside the rounded edge.
				var q := (Vector2(x + 0.5, y + 0.5) - Vector2.ONE * px / 2.0).abs() - Vector2.ONE * (px / 2.0 - r)
				var inside := r - q.max(Vector2.ZERO).length() - minf(maxf(q.x, q.y), 0.0)
				var there := clampf(inside + 0.5, 0.0, 1.0)
				if not whole:
					there *= clampf(line - inside + 0.5, 0.0, 1.0)
				image.set_pixel(x, y, Color(1, 1, 1, there))
		_stamps[name_] = ImageTexture.create_from_image(image)
	return _stamps[name_]
