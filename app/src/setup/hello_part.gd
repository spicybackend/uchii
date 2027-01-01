class_name HelloPart
extends SetupPart
## The first page. The button pressed here is the one that confirms from then
## on, and tells which controller it is. So there is no ring: every press of one
## of the two counts.

const MIDDLE := Vector2(-325, 365)
const FAR := 103.0
const BIG := 96.0


func _init(from: SetupDesk) -> void:
	super("hello", from)


func _enter_tree() -> void:
	Input.joy_connection_changed.connect(_connected)
	_connected(-1, false)


func _exit_tree() -> void:
	Input.joy_connection_changed.disconnect(_connected)


## Without a controller the hints are those of the keyboard from the start.
func _connected(_device: int, _on: bool) -> void:
	KeyHints.on = not has_pad()
	changed.emit()


static func has_pad() -> bool:
	return not Input.get_connected_joypads().is_empty()


func look() -> Array:
	return [has_pad(), desk.is_looking.call(), desk.count()]


func buttons() -> Array:
	return []


func start() -> Array:
	return ["", ""]


func hints() -> Array:
	return [["accept", "Go on"]] if KeyHints.on or not has_pad() else []


## Godot tells only what the button does now, so which of the two it was follows
## from who confirms now. A key says nothing about that.
func press(action: String) -> bool:
	if action not in ["accept", "back"]:
		# Any other could be a try. Only Menu leads out, as its hint says.
		return action != "menu"
	if KeyHints.on:
		if action == "accept":
			done.emit()
		return true
	choose((action == "accept") == bool(Prefs.read("controls/swap_confirm")))
	return true


## `right`: the button on the right says yes, not the one at the bottom.
func choose(right: bool) -> void:
	if right != Prefs.read("controls/swap_confirm"):
		Prefs.write("controls/swap_confirm", right)
		desk.tools.redraw.call()
	done.emit()


func draw() -> void:
	var top := minf(150, on.size.y * 0.19)
	var left := 64.0
	var icon := TextureRect.new()
	icon.texture = load("res://icon.svg")
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	on._put(icon, Vector2(left, top), Vector2(92, 92))
	on._put(Look.label(SetupWords.HELLO, 52, 900), Vector2(left, top + 104), Vector2(600, 72))
	on._words(on._page, SetupWords.HELLO_PRESS if has_pad() else SetupWords.HELLO_KEYS, 27, Vector2(left, top + 188), 600, Look.c.text, 800)
	on._words(on._page, SetupWords.HELLO_MORE if has_pad() else SetupWords.HELLO_KEYS_MORE, 20, Vector2(left, top + 236), 540, Look.c.muted)
	_draw_search(Vector2(left, top + 406))
	var middle := Vector2(on.size.x + MIDDLE.x, MIDDLE.y)
	if has_pad():
		_face("top", middle + Vector2(0, -FAR))
		_face("left", middle + Vector2(-FAR, 0))
		_face("right", middle + Vector2(FAR, 0), true)
		_face("bottom", middle + Vector2(0, FAR), true)
	else:
		_enter(middle)


func _draw_search(at: Vector2) -> void:
	var looks: bool = desk.is_looking.call()
	var n := desk.count()
	var parts: Array = [ProgressRing.new(30) if looks else StatusPill.badge("good" if n > 0 else "question", 30), Look.label(SetupWords.games_title(n if not looks else 0, looks), 19)]
	if looks and n > 0:
		parts.append(Look.label("%d so far" % n, 19, 700, Look.c.muted))
	var pill := Look.pill(parts, 64, Look.c.panel, 18, 24, 14)
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	on._put(pill, at)


func _face(place: String, middle: Vector2, yes := false) -> void:
	var p := Face.new(ButtonIcons.mark(place), yes)
	on._put(p, middle - Vector2.ONE * 60, Vector2.ONE * 120)
	if yes:
		Layer.on_tap(p, choose.bind(place == "right"), p.show_mouse)


func _enter(middle: Vector2) -> void:
	var p := PanelContainer.new()
	var b := Look.box(Look.c.text, 24)
	b.border_color = Look.c.text.lerp(Look.c.bg, 0.4)
	b.border_width_bottom = 10
	b.content_margin_bottom = 10
	p.add_theme_stylebox_override("panel", b)
	var l := Look.label("Enter", 42, 900, Look.c.bg)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	on._put(p, middle - Vector2(130, 60), Vector2(260, 120))
	Layer.on_tap(p, done.emit)


class Face:
	extends Control
	var _yes: bool
	var _mouse := false

	func _init(mark: String, yes: bool) -> void:
		_yes = yes
		mouse_filter = MOUSE_FILTER_IGNORE
		var ink: Color = Look.c.bg if yes else Look.c.muted
		var inside: Control = Look.icon(mark.trim_prefix("icon:"), 46, ink) if mark.begins_with("icon:") else Look.label(mark, 42, 900, ink)
		if inside is Label:
			inside.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			inside.size = Vector2.ONE * 120
		else:
			inside.position = Vector2.ONE * 37
			inside.size = Vector2.ONE * 46
		add_child(inside)
		mouse_exited.connect(func() -> void:
			_mouse = false
			queue_redraw())

	func show_mouse() -> void:
		_mouse = true
		queue_redraw()

	func _draw() -> void:
		var middle := size / 2
		draw_circle(middle, BIG / 2, Look.c.text if _yes else Look.c.well, true, -1.0, true)
		if _yes:
			draw_arc(middle, 57 if not _mouse else 56, 0, TAU, 96, Look.c.line, 5 if not _mouse else 8, true)
