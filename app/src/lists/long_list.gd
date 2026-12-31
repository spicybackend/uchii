class_name LongList
extends DragList
## A list of any length: only the rows in sight exist. It asks for what a row
## says when that comes into sight, see ListRow.

## A tap or click on a row.
signal picked(i: int)
## The mouse is on this row.
signal entered(i: int)

const STEP := ListRowView.TALL + 4.0
## Pictures are asked for once the list is a bit calmer, or a fast scroll
## would load hundreds that nobody sees.
const CALM := 0.06

## Gives the ListRow at a place.
var row_of := func(_i: int) -> ListRow: return ListRow.new()
## Gives the picture of a game, or null when it follows.
var picture_of := func(_g: Game) -> Texture2D: return null
var count := 0
var at := 0
## The player is in here, not beside it.
var is_here := false:
	set(on):
		is_here = on
		_mark()

## `{ place: ListRowView }`
var _views := {}
var _calm := Timer.new()


func _init() -> void:
	super()
	tapped.connect(func(place: Vector2) -> void:
		if _row_at(place) >= 0:
			picked.emit(_row_at(place)))
	hovered.connect(func(place: Vector2) -> void:
		if _row_at(place) >= 0:
			entered.emit(_row_at(place)))
	resized.connect(redraw)
	_calm.one_shot = true
	_calm.wait_time = CALM
	_calm.timeout.connect(_ask_pictures)
	add_child(_calm)


## Other rows, `at` the one to be on. `by` rows came or went above it: what is
## in sight stays where it is.
func show_rows(count_: int, at_: int, by := 0) -> void:
	var was_moving := _slide != null and _slide.is_running()
	if was_moving:
		_slide.kill()
	count = count_
	at = clampi(at_, 0, maxi(0, count - 1))
	_drop_all()
	scroll += by * STEP
	set_tall(maxf(0.0, count * STEP - 4.0))
	if was_moving and is_here:
		reveal_here(false)


func redraw() -> void:
	_drop_all()
	_put(clampf(scroll, 0.0, most()))


func _drop_all() -> void:
	for v: Control in _views.values():
		strip.remove_child(v)
		v.queue_free()
	_views.clear()


func _put(y: float) -> void:
	super(y)
	if not is_inside_tree() or size.y <= 0:
		return
	var from := maxi(0, floori(y / STEP))
	var to := mini(count, ceili((y + size.y) / STEP))
	for i: int in _views.keys():
		if i < from or i >= to:
			strip.remove_child(_views[i])
			_views[i].queue_free()
			_views.erase(i)
	for i in range(from, to):
		if not _views.has(i):
			_make(i, row_of.call(i))


func _make(i: int, r: ListRow) -> void:
	var v := ListRowView.new(r, is_here and i == at, size.x)
	v.position = Vector2(0, i * STEP)
	v.size = Vector2(size.x, ListRowView.TALL)
	strip.add_child(v)
	_views[i] = v
	if _calm.is_stopped():
		_calm.start()


func _ask_pictures() -> void:
	for i: int in _views:
		var v: ListRowView = _views[i]
		if not v.has_picture and v.row.game:
			var t: Texture2D = picture_of.call(v.row.game)
			if t:
				v.show_picture(t)


## The picture of the game with this key came.
func show_picture(key: String, t: Texture2D) -> void:
	for v: ListRowView in _views.values():
		if v.row.game and v.row.game.key() == key:
			v.show_picture(t)


## Another picture: the old one stays until it is there.
func renew_picture(key: String) -> void:
	for v: ListRowView in _views.values():
		if v.row.game and v.row.game.key() == key:
			v.has_picture = false
	_calm.start()


## The rows may say something else. Only those that do are made again.
func update() -> void:
	for i: int in _views.keys():
		var r: ListRow = row_of.call(i)
		var v: ListRowView = _views[i]
		if r.look() == v.row.look() or (r.progress >= 0.0 and v.row.progress >= 0.0 and (r.value == "") == (v.row.value == "") and r.below == v.row.below):
			v.show_progress(r)
			continue
		var t := v._picture.texture
		strip.remove_child(v)
		v.queue_free()
		_make(i, r)
		if t and r.game and v.row.game and r.game.key() == v.row.game.key():
			_views[i].show_picture(t)
			_views[i].has_picture = false


func in_sight() -> Array:
	return _views.keys()


func _mark() -> void:
	for i: int in _views:
		_views[i].show_here(is_here and i == at)


## False when there is none that way.
func step(by: int) -> bool:
	var to := clampi(at + by, 0, maxi(0, count - 1))
	if to == at:
		return false
	go(to)
	return true


func go(to: int, smooth := true) -> void:
	at = clampi(to, 0, maxi(0, count - 1))
	reveal_here(smooth)
	_mark()


func reveal_here(smooth := true) -> void:
	reveal(at * STEP, at * STEP + ListRowView.TALL, smooth)


func _row_at(place: Vector2) -> int:
	var i := floori(place.y / STEP)
	return i if i >= 0 and i < count and place.y - i * STEP <= ListRowView.TALL else -1
