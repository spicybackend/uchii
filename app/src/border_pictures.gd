class_name BorderPictures
extends Node
## Small previews of borders with a game's place in them, and the community's
## pictures, fetched when they are asked for.

## `picture` is null when it could not be fetched.
signal drawn(id: String, picture: Texture2D)

var _web := Web.new()
## Previews are made for the shape of this screen.
var _screen: Vector2i
var _system: String


func _init(system: String, screen: Vector2i) -> void:
	_system = system
	_screen = screen


func _ready() -> void:
	add_child(_web)


func want(id: String) -> void:
	var url := Borders.url(id)
	if url == "" or FileAccess.file_exists(Borders.file_of(id)):
		_work(id, PackedByteArray())
		return
	_web.fetch(url, func(code: int, body: PackedByteArray) -> void:
		if code == 200:
			_work(id, body)
		else:
			_done(id, null))


## The page may close while a worker is still at it. So the worker gets only
## what it needs, and nothing of this node.
func _work(id: String, body: PackedByteArray) -> void:
	var size := Vector2i(640, maxi(360, roundi(640.0 * _screen.y / _screen.x)))
	var system := _system
	var me: WeakRef = weakref(self)
	WorkerThreadPool.add_task(func() -> void: BorderPictures._tell.call_deferred(me, id, BorderPictures._make(id, system, size, body)))


static func _tell(me: WeakRef, id: String, i: Image) -> void:
	var node := me.get_ref() as BorderPictures
	if node and not node.is_queued_for_deletion():
		node._done(id, i)


## `body`: a picture just fetched, or empty. Only a whole one is kept: half a
## one would stay broken.
static func _make(id: String, system: String, size: Vector2i, body: PackedByteArray) -> Image:
	if not body.is_empty():
		if Art.decode(body) == null:
			return null
		DirAccess.make_dir_recursive_absolute(Borders.file_of(id).get_base_dir())
		var f := FileAccess.open(Borders.file_of(id), FileAccess.WRITE)
		if f == null or not f.store_buffer(body):
			return null
		f.close()
	var m := Borders.make(id, system, size)
	if m == null:
		return null
	var out := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	out.fill(Color.BLACK)
	_scene(out, m.window)
	out.blend_rect(m.image, Rect2i(Vector2i.ZERO, size), Vector2i.ZERO)
	out.generate_mipmaps()
	return out


## A made-up game, so that it is clear where the picture will be.
static func _scene(i: Image, w: Rect2i) -> void:
	var u := w.size.y / 12.0
	i.fill_rect(w, Color("#8FD0E8"))
	var put := func(x: float, y: float, wide: float, tall: float, c: String) -> void:
		i.fill_rect(Rect2i(w.position + Vector2i(Vector2(x * w.size.x, y * u)), Vector2i(Vector2(wide * w.size.x, ceilf(tall * u)))).intersection(w), Color(c))
	put.call(0.12, 2.0, 0.2, 1.0, "#F4FBFD")
	put.call(0.17, 1.4, 0.1, 0.7, "#F4FBFD")
	put.call(0.62, 3.0, 0.24, 1.0, "#F4FBFD")
	put.call(0.0, 8.0, 0.42, 4.1, "#6FBF73")
	put.call(0.42, 9.4, 0.58, 2.7, "#5AA95F")
	put.call(0.58, 6.0, 0.26, 0.9, "#D98E5B")
	put.call(0.2, 6.5, 0.08, 1.5, "#E8566B")


func _done(id: String, i: Image) -> void:
	drawn.emit(id, ImageTexture.create_from_image(i) if i else null)
