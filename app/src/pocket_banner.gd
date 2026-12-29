class_name PocketBanner
extends Control
## The chosen game, large: its art, name and facts.

signal play
## The player has stayed on this game for a moment.
signal settled(game: Game)

var art: Art
var game: Game

var _back: RoundedPicture
var _front: RoundedPicture
var _logo := TextureRect.new()
var _title: Label
var _facts := HBoxContainer.new()
var _play: PanelContainer
var _play_text: Label
## Stands in for a picture of a system or a ROM game.
var _shape: SystemPicture
var _base := Panel.new()
var _status := HBoxContainer.new()
var _clock: Label
var _power: HBoxContainer
var _fade: Tween
var _settle := Timer.new()
var _stay := Timer.new()
var _video: VideoStreamPlayer


func _init(loader: Art) -> void:
	art = loader
	var base := _base
	base.add_theme_stylebox_override("panel", Look.box(Look.c.well, 40, 10))
	base.set_anchors_preset(PRESET_FULL_RECT)
	base.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(base)
	_back = _picture()
	_front = _picture()
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_logo)
	_title = Look.label("", 46, 900, Color.WHITE)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	_title.add_theme_constant_override("shadow_offset_y", 2)
	_title.add_theme_constant_override("shadow_outline_size", 8)
	add_child(_title)
	_facts.add_theme_constant_override("separation", 10)
	add_child(_facts)
	_add_play()
	_clock = Look.label("", 18)
	_power = HBoxContainer.new()
	_power.add_theme_constant_override("separation", 6)
	_status.add_child(Look.pill([_clock, _power]))
	add_child(_status)
	_settle.one_shot = true
	_settle.wait_time = 0.09
	_settle.timeout.connect(_load)
	add_child(_settle)
	_stay.one_shot = true
	_stay.wait_time = 1.4
	_stay.timeout.connect(func() -> void:
		if game:
			settled.emit(game))
	add_child(_stay)
	art.loaded.connect(_art_came)
	resized.connect(_place)


func _add_play() -> void:
	_play_text = Look.label("Open" if game and game.is_system() else "Play", 19, 900, Look.on_accent)
	_play = Look.pill([Look.glyph(Pad.glyph("accept"), Look.on_accent, Color.WHITE if Look.on_accent == Look.INK else Look.INK), _play_text], 46, Look.c.accent, 10, 24)
	_play.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
			play.emit())
	add_child(_play)


## Takes on another accent colour.
func recolour() -> void:
	var was := _play
	_add_play()
	_play.visible = was.visible
	_play.modulate = was.modulate
	remove_child(was)
	was.queue_free()
	_place()


func _picture() -> RoundedPicture:
	var p := RoundedPicture.new(40.0, 0.0, Color.WHITE, 0.5)
	p.set_anchors_preset(PRESET_FULL_RECT)
	p.modulate.a = 0.0
	add_child(p)
	return p


func show_game(g: Game) -> void:
	game = g
	stop_video()
	_play.visible = g != null
	for f in _facts.get_children():
		f.queue_free()
	if g == null:
		return
	_play_text.text = "Open" if g.is_system() else "Play"
	_show_shape(g)
	if g.is_system():
		_facts.add_child(Look.fact("game-controller", "1 game" if g.count == 1 else "%d games" % g.count, Look.BLUE))
	else:
		_facts.add_child(Look.fact({"steam": "steam-logo", "rom": "disc"}.get(g.store, "storefront"), g.store_name(), Look.BLUE))
	_facts.add_child(Look.fact("clock", g.playtime_text(), Look.AMBER))
	var when := g.last_played_text(int(Time.get_unix_time_from_system()), Time.get_time_zone_from_system().bias)
	if when != "":
		_facts.add_child(Look.fact("calendar-blank", when, Look.GREEN))
	if g.achievements > 0:
		_facts.add_child(Look.fact("medal", "%d of %d" % [g.unlocked, g.achievements], Look.AMBER))
	if g.needs_update:
		_facts.add_child(Look.fact("arrows-clockwise", "Update waiting", Look.BLUE))
	_title.text = g.title
	_title.visible = g.logo == ""
	_logo.texture = null
	# Pictures wait until the player stops on a game.
	_settle.start()
	_stay.start()


## A system, and a ROM game without a banner, gets its colour and shape.
func _show_shape(g: Game) -> void:
	if _shape:
		_shape.queue_free()
		_shape = null
	var plain := g.system != "" and g.hero == ""
	_base.add_theme_stylebox_override("panel", Look.box(SystemPicture.tint(g.system) if plain and g.logo == "" else ArtworkLayer.BEHIND_LOGO if plain else Look.c.well, 40, 10))
	_title.add_theme_color_override("font_color", Look.c.text if plain else Color.WHITE)
	_title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.0 if plain else 0.55))
	if plain:
		_shape = SystemPicture.new(g.system, false)
		add_child(_shape)
		move_child(_shape, _base.get_index() + 1)
	_place()


## `percent` below 0 when there is no battery.
func show_status(time: String, percent: int, charging: bool) -> void:
	_clock.text = time
	for n in _power.get_children():
		n.queue_free()
	if percent >= 0:
		var level := "battery-charging" if charging else "battery-high" if percent > 60 else "battery-medium" if percent > 20 else "battery-low"
		_power.add_child(Look.icon(level, 26))
		_power.add_child(Look.label("%d%%" % percent, 17))


## Play belongs to the game's own tile: hidden while on a widget or a slot.
func offer_play(on: bool) -> void:
	_play.modulate.a = 1.0 if on else 0.0


## Counts the moment again, after a menu or a game.
func linger() -> void:
	if game and _video == null and is_inside_tree():
		_stay.start()


func play_video(file: String) -> void:
	stop_video()
	var s: VideoStream = ClassDB.instantiate("FFmpegVideoStream")
	s.file = ProjectSettings.globalize_path(file)
	_video = VideoStreamPlayer.new()
	_video.stream = s
	_video.expand = true
	_video.volume = 0.0
	_video.mouse_filter = MOUSE_FILTER_IGNORE
	_video.set_anchors_preset(PRESET_FULL_RECT)
	_video.modulate.a = 0.0
	RoundedPicture.cut(_video, 40.0, 0.0, Color.WHITE, 0.5)
	_video.finished.connect(stop_video)
	add_child(_video)
	move_child(_video, _front.get_index() + 1)
	_video.play()
	# The first pictures take a moment to come.
	_video.create_tween().tween_property(_video, "modulate:a", 1.0, 0.6).set_delay(0.25)


## Fades back to the picture.
func stop_video() -> void:
	_stay.stop()
	if _video == null:
		return
	var v := _video
	_video = null
	var t := v.create_tween()
	t.tween_property(v, "modulate:a", 0.0, 0.25)
	t.tween_callback(v.queue_free)


func refresh(g: Game) -> void:
	if g == game:
		show_game(g)


func _load() -> void:
	if game == null:
		return
	var hero := art.want("hero", game)
	if hero:
		_cross_to(hero)
	elif game.hero == "":
		_cross_to(null)
	if game.logo != "":
		_logo.texture = art.want("logo", game)


func _art_came(id: String, texture: Texture2D) -> void:
	if game == null or not _settle.is_stopped():
		return
	if id == "hero/" + game.key():
		_cross_to(texture)
	elif id == "logo/" + game.key():
		_logo.texture = texture
		_title.visible = texture == null


func _cross_to(texture: Texture2D) -> void:
	if _front.texture == texture and _front.modulate.a > 0.0:
		return
	if _fade:
		_fade.kill()
	_back.texture = _front.texture
	_back.modulate.a = 1.0 if _back.texture else 0.0
	_front.texture = texture
	_front.modulate.a = 0.0
	_fade = create_tween()
	if texture:
		_fade.tween_property(_front, "modulate:a", 1.0, 0.22)
	else:
		_fade.tween_property(_back, "modulate:a", 0.0, 0.22)


func _place() -> void:
	var area := Rect2(56, 76, minf(size.x * 0.32, 420), size.y - 76 - 86)
	_logo.position = area.position
	_logo.size = area.size
	_title.position = area.position
	_title.size = Vector2(size.x * 0.55, area.size.y)
	_facts.position = Vector2(20, size.y - 66)
	_play.reset_size()
	_play.position = Vector2(size.x - 20 - _play.size.x, size.y - 66)
	if _shape:
		_shape.size = Vector2.ONE * (size.y - 90)
		_shape.position = Vector2(size.x * 0.66, 45)
	_status.size = Vector2(size.x - 40, 46)
	_status.alignment = BoxContainer.ALIGNMENT_END
	_status.position = Vector2(20, 20)
