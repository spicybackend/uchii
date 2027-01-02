class_name SetupPicker
extends SetupPlace
## The choices for the Uchii button as a card of the setup. The ButtonPicker in
## it belongs to the part, and goes from one drawing of the page to the next.

const PAD := 16.0

var picker: ButtonPicker
## The ring or the button that confirms works in here, so the page tells it.
var is_busy := false


func _init(id_: String, what: ButtonPicker, at: Rect2, is_plain := false) -> void:
	super(id_)
	picker = what
	position = at.position
	size = at.size
	if not is_plain:
		var back := Panel.new()
		back.mouse_filter = MOUSE_FILTER_IGNORE
		back.add_theme_stylebox_override("panel", Look.box(Look.c.panel, 34, 24))
		back.size = at.size
		add_child(back)
	if picker.get_parent():
		picker.get_parent().remove_child(picker)
	picker.active = false
	picker.position = Vector2.ZERO if is_plain else Vector2.ONE * PAD
	picker.size = at.size - picker.position * 2
	add_child(picker)


func _ready() -> void:
	picker.refresh()


## The mouse or a finger went to another choice.
func moved() -> void:
	if not is_busy:
		entered.emit(item())


func item() -> String:
	return picker.item()


func be_on(what: String) -> void:
	picker.be_on(what)


func come_in(from: Rect2, way: Vector2i) -> void:
	picker.be_on(picker.items()[nearest(picker.places().map(_on_page), from, way)])


func _on_page(r: Rect2) -> Rect2:
	return Rect2(position + picker.position + r.position, r.size)


func spot() -> Rect2:
	return _on_page(picker.places()[picker.items().find(item())])


func step(way: Vector2i) -> bool:
	is_busy = true
	var did := picker.move(way)
	is_busy = false
	return did


func press(_by := 1) -> void:
	is_busy = true
	picker.press()
	is_busy = false


func does() -> String:
	return picker.does()


func mark() -> void:
	if picker and picker.get_parent() == self:
		picker.active = is_here
