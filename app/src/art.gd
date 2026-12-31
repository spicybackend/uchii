class_name Art
extends Node
## Loads pictures off the main thread and keeps the recent ones.

signal loaded(id: String, texture: Texture2D)
## A picture for the game with this key is being fetched, or no longer.
signal fetching(key: String, on: bool)

const TILE := 384
const KEEP := 90

var web: Web
var _have := {}
var _busy := {}
## `[kind, game]` by id: their files changed while they were being loaded.
var _again := {}
var _fetching := {}


## The picture if it is here already. If not, null, and `loaded` follows.
func want(kind: String, g: Game) -> Texture2D:
	var id := kind + "/" + g.key()
	if not _is_new(id):
		return _kept(id)
	var files := [g.hero, g.cover, g.logo, g.square]
	var me := get_instance_id()
	WorkerThreadPool.add_task(func() -> void:
		var image := _make(kind, files[0], files[1], files[2], files[3])
		_give(me, id, image))
	return null


## The same for a picture from the web, kept only while Uchii runs. Its id is
## "url/" and the address.
func want_url(url: String) -> Texture2D:
	var id := "url/" + url
	if not _is_new(id):
		return _kept(id)
	var me := get_instance_id()
	web.fetch(url, func(code: int, body: PackedByteArray) -> void:
		WorkerThreadPool.add_task(func() -> void:
			var image := _shrunk(decode(body), 640) if code == 200 else null
			_give(me, id, image)))
	return null


## The same for any picture file. Its id is "file/" and the path.
func want_file(path: String) -> Texture2D:
	var id := "file/" + path
	if not _is_new(id):
		return _kept(id)
	var me := get_instance_id()
	WorkerThreadPool.add_task(func() -> void:
		var image := _shrunk(read(path), 1000)
		_give(me, id, image))
	return null


## From a worker. Uchii may have been closed while it was at work.
static func _give(to: int, id: String, image: Image) -> void:
	var art := instance_from_id(to) as Art
	if art:
		art._done.call_deferred(id, image)


## True once: the caller has to fetch it then.
func _is_new(id: String) -> bool:
	if _have.has(id) or _busy.has(id):
		return false
	_busy[id] = true
	return true


func _kept(id: String) -> Texture2D:
	if not _have.has(id):
		return null
	var t: Texture2D = _have[id]
	_have.erase(id)
	_have[id] = t
	return t


func mark(g: Game, on: bool) -> void:
	if on:
		_fetching[g.key()] = true
	else:
		_fetching.erase(g.key())
	fetching.emit(g.key(), on)


func is_fetching(g: Game) -> bool:
	return _fetching.has(g.key())


## Puts a loader on `tile`, or takes it off. Only where there is no picture.
func show_loader(tile: Control, g: Game, tall: float) -> void:
	var has := tile.has_node("Loader")
	var wants: bool = is_fetching(g) and tile.get_node("Picture").texture == null
	if wants and not has:
		tile.add_child(ProgressRing.on_tile(tall))
	elif has and not wants:
		var old := tile.get_node("Loader")
		old.name = "Gone"
		old.queue_free()


## Drops what was kept for `g`, after its files changed.
func forget(g: Game) -> void:
	for kind: String in ["tile", "whole", "hero", "logo"]:
		var id := kind + "/" + g.key()
		_have.erase(id)
		if _busy.has(id):
			_again[id] = [kind, g]


func _done(id: String, image: Image) -> void:
	_busy.erase(id)
	if _again.has(id):
		# Made from the files of before.
		var one: Array = _again[id]
		_again.erase(id)
		want(one[0], one[1])
		return
	var t: Texture2D = ImageTexture.create_from_image(image) if image else null
	_have[id] = t
	while _have.size() > KEEP:
		_have.erase(_have.keys()[0])
	loaded.emit(id, t)


static func _make(kind: String, hero: String, cover: String, logo: String, square := "") -> Image:
	match kind:
		"hero":
			return _mips(read(hero))
		"whole":
			# The box as it was, unless the player chose a picture himself.
			for path: String in [square, cover, hero] if square.get_file().get_basename() == "square" else [cover, square, hero]:
				var one := read(path)
				if one:
					return _shrunk(one, 512)
			return null
		"logo":
			var l := read(logo)
			if l == null:
				return null
			var used := l.get_used_rect()
			return _mips(l.get_region(used)) if used.has_area() else null
	var whole := read(square)
	if whole:
		return _mips(_square(whole, 0.5))
	return _mips(tile(read(hero), read(cover), read(logo)))


## Steam has no square art, so a tile is the wide picture's middle with the
## game's logo on it. That keeps every name readable.
static func tile(hero: Image, cover: Image, logo: Image) -> Image:
	if hero == null or logo == null:
		if cover:
			return _framed(cover)
		return _square(hero, 0.5) if hero else null
	var out := _square(hero, 0.5)
	var used := logo.get_used_rect()
	if not used.has_area():
		return out
	var shade := Image.create_empty(TILE, TILE, false, Image.FORMAT_RGBA8)
	shade.fill(Color(0.05, 0.03, 0.08, 0.34))
	out.blend_rect(shade, Rect2i(0, 0, TILE, TILE), Vector2i.ZERO)
	var l := logo.get_region(used)
	l.convert(Image.FORMAT_RGBA8)
	var fit := minf(TILE * 0.74 / l.get_width(), TILE * 0.5 / l.get_height())
	l.resize(maxi(1, int(l.get_width() * fit)), maxi(1, int(l.get_height() * fit)), Image.INTERPOLATE_LANCZOS)
	@warning_ignore("integer_division")
	out.blend_rect(l, Rect2i(Vector2i.ZERO, l.get_size()), (Vector2i(TILE, TILE) - l.get_size()) / 2)
	return out


## A tall picture whole, its name included, on a soft copy of itself.
static func _framed(cover: Image) -> Image:
	var out := _square(cover, 0.5)
	out.resize(12, 12, Image.INTERPOLATE_LANCZOS)
	out.resize(TILE, TILE, Image.INTERPOLATE_CUBIC)
	out.adjust_bcs(0.6, 1.0, 1.1)
	var whole := cover.duplicate() as Image
	whole.convert(Image.FORMAT_RGBA8)
	var fit := float(TILE) / maxi(whole.get_width(), whole.get_height())
	whole.resize(maxi(1, int(whole.get_width() * fit)), maxi(1, int(whole.get_height() * fit)), Image.INTERPOLATE_LANCZOS)
	@warning_ignore("integer_division")
	out.blend_rect(whole, Rect2i(Vector2i.ZERO, whole.get_size()), (Vector2i(TILE, TILE) - whole.get_size()) / 2)
	return out


static func _square(from: Image, along: float) -> Image:
	var s := mini(from.get_width(), from.get_height())
	var free := from.get_size() - Vector2i(s, s)
	var part := from.get_region(Rect2i(Vector2i(int(free.x * 0.5), int(free.y * along)), Vector2i(s, s)))
	part.convert(Image.FORMAT_RGBA8)
	part.resize(TILE, TILE, Image.INTERPOLATE_LANCZOS)
	return part


static func _shrunk(i: Image, most: int) -> Image:
	if i and maxi(i.get_width(), i.get_height()) > most:
		var fit := float(most) / maxi(i.get_width(), i.get_height())
		i.resize(maxi(1, int(i.get_width() * fit)), maxi(1, int(i.get_height() * fit)), Image.INTERPOLATE_LANCZOS)
	return _mips(i)


static func _mips(i: Image) -> Image:
	if i:
		i.generate_mipmaps()
	return i


## Whether these bytes begin as a picture does. A page of a hotel's network can
## come in place of one.
static func is_picture(bytes: PackedByteArray) -> bool:
	return bytes.size() >= 12 and ((bytes[0] == 0xFF and bytes[1] == 0xD8) or (bytes[0] == 0x89 and bytes[1] == 0x50) or bytes.slice(8, 12).get_string_from_ascii() == "WEBP")


static func read(path: String) -> Image:
	return decode(FileAccess.get_file_as_bytes(path)) if path != "" else null


## The picture in `bytes` by what they hold, not by its name.
static func decode(bytes: PackedByteArray) -> Image:
	if bytes.size() < 12:
		return null
	var i := Image.new()
	var err := ERR_FILE_UNRECOGNIZED
	if bytes[0] == 0xFF and bytes[1] == 0xD8:
		err = i.load_jpg_from_buffer(bytes)
	elif bytes[0] == 0x89 and bytes[1] == 0x50:
		err = i.load_png_from_buffer(bytes)
	elif bytes.slice(8, 12).get_string_from_ascii() == "WEBP":
		err = i.load_webp_from_buffer(bytes)
	return i if err == OK and not i.is_empty() else null
