class_name Borders
## What stands around a game in RetroArch: nothing, one of Uchii's own drawings
## or a picture from the community. RetroArch calls these overlays.
##
## The picture is made for the size of the screen before a game starts, with
## the place of the game in it. So nothing is stretched, whatever the screen.

const NONE := "none"
## libretro's collection, at one exact state of it. Fetched only when the
## player looks at them, and never part of Uchii.
const FROM := "https://raw.githubusercontent.com/libretro/overlay-borders/9aceca2dd514c589a57d40086557b804851aafcf/16x9%20Collections/"
const FOLDER := "user://borders"
## The end of the names of our settings files, to know them again.
const MARK := " uchii.cfg"
## Goes up when a drawing or the fitting changes, so that all are made anew.
const VERSION := 1
## RetroArch's own values for all that a border changes.
const USUAL := {
	"input_overlay": "", "input_overlay_enable": "false", "input_overlay_opacity": "0.7", "input_overlay_hide_in_menu": "true",
	"input_overlay_hide_when_gamepad_connected": "false", "video_scale_integer": "false", "aspect_ratio_index": "22",
	"custom_viewport_x": "0", "custom_viewport_y": "0", "custom_viewport_width": "0", "custom_viewport_height": "0",
	"video_viewport_bias_x": "0.5", "video_viewport_bias_y": "0.5",
}
## Width for height, and lines of the picture for the handhelds.
const HANDHELD := {"gb": [10.0 / 9, 144], "gbc": [10.0 / 9, 144], "gba": [1.5, 160], "gamegear": [4.0 / 3, 144]}
## These show 4:3 on a television. Systems with two screens, or with upright
## games between the others, are left out: a border would squash them.
const ON_TV: Array[String] = ["nes", "snes", "n64", "psx", "mastersystem", "megadrive", "segacd", "sega32x", "saturn", "dreamcast", "neogeo"]
const SHELLS := {"gb": ["stone", "mint", "coal"], "gbc": ["berry", "grape", "butter", "mint"], "gba": ["grape", "stone", "coal"], "gamegear": ["coal", "stone", "berry"]}
const NAMES := {"stone": "Stone", "mint": "Mint", "berry": "Berry", "grape": "Grape", "butter": "Butter", "coal": "Coal", "walnut": "Walnut", "night": "Night", "cream": "Cream"}
const DOTS := {"peach": "#F2A07B", "sky": "#7FB2E5", "mint": "#79C7A5", "butter": "#EBC765", "plain": "#A9A6B5"}
const NOSH := {
	"gb": ["Nintendo-Game-Boy"], "gbc": ["Nintendo-Game-Boy-Color"], "gba": ["Nintendo-Game-Boy-Advance"], "gamegear": ["Sega-Game-Gear"],
	"nes": ["Nintendo-Entertainment-System", "Nintendo-Famicom"], "snes": ["Super-Nintendo-Entertainment-System", "Nintendo-Super-Famicom"],
	"n64": ["Nintendo-64"], "psx": ["Sony-Playstation"], "mastersystem": ["Sega-Master-System"], "megadrive": ["Sega-Genesis", "Sega-Genesis-16bit"],
	"segacd": ["Sega-CD"], "sega32x": ["Sega-32X"], "saturn": ["Sega-Saturn"], "neogeo": ["SNK-Neo-Geo-Horizontal"],
}
## `{ file: name }`
const NYNY := {
	"gb": {"NintendoGameBoy": "Game Boy"},
	"gbc": {"NintendoGameBoyColorRouge": "Game Boy Color, red", "NintendoGameBoyColorBleu": "Game Boy Color, blue", "NintendoGameBoyColorVert": "Game Boy Color, green",
		"NintendoGameBoyColorJaune": "Game Boy Color, yellow", "NintendoGameBoyColorNoir": "Game Boy Color, black"},
	"gamegear": {"SegaGameGear": "Game Gear"},
	"nes": {"NintendoEntertainmentSystem": "Nintendo Entertainment System", "NintendoFamilyComputer": "Family Computer"},
	"snes": {"NintendoSuperNintendo": "Super Nintendo", "NintendoSuperFamicom": "Super Famicom", "NintendoSNES": "Super Nintendo, grey"},
	"n64": {"NintendoN64": "Nintendo 64"}, "psx": {"SonyPlaystation": "PlayStation"}, "mastersystem": {"SegaMasterSystem": "Master System"},
	"megadrive": {"SegaMegadrive": "Mega Drive", "SegaGenesis": "Genesis"}, "segacd": {"SegaMegaCD": "Mega CD", "SegaCD": "Sega CD"},
	"sega32x": {"Sega32X": "32X"}, "saturn": {"SegaSaturnEU": "Saturn", "SegaSaturnJAP": "Saturn, Japan"}, "dreamcast": {"SegaDreamcast": "Dreamcast"},
	"neogeo": {"SNKNeoGeo": "Neo Geo", "SNKNeoGeoMVS": "Neo Geo MVS"},
}


static func takes(system: String) -> bool:
	return HANDHELD.has(system) or system in ON_TV


## A border belongs to RetroArch with Uchii's settings.
static func is_for(choice: String) -> bool:
	return choice.begins_with("ra:") and Emulators.uses_ours("retroarch")


## What there is for a system, `{ id, name, by }` each. The id is kept in the
## settings, so it stays the same.
static func all(system: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not takes(system):
		return out
	for colour: String in SHELLS.get(system, []):
		out.append({"id": "shell/" + colour, "name": NAMES[colour], "by": ""})
	if system in ON_TV:
		for colour: String in BorderDrawing.TVS:
			out.append({"id": "tv/" + colour, "name": NAMES[colour] + " TV", "by": ""})
	out.append({"id": "dots/" + RomSystems.ALL[system].tint, "name": "Dots", "by": ""})
	for f: String in NOSH.get(system, []):
		out.append({"id": "nosh01/" + f, "name": f.replace("-", " "), "by": "Nosh01"})
	var theirs: Dictionary = NYNY.get(system, {})
	for f: String in theirs:
		out.append({"id": "nyny77/" + f, "name": theirs[f], "by": "NyNy77"})
	return out


## Where a community picture is, or "" for one of ours.
static func url(id: String) -> String:
	var f := id.get_slice("/", 1).uri_encode()
	var custom := OS.get_environment("UCHII_BORDERS")
	var from := custom if custom != "" else FROM
	match id.get_slice("/", 0):
		"nosh01": return from + "Nosh01%201440%20Plain/" + f + "-Bezel-16x9-2560x1440.png"
		"nyny77": return from + "NyNy77%201080%20Bezel/" + f + "-nyny77.png"
	return ""


static func file_of(id: String) -> String:
	return "%s/%s.png" % [FOLDER, id]


# ---- what the player chose


## For a game: its own choice, or else that of its system.
static func chosen(system: String, key := "") -> String:
	var own: Variant = Prefs.read("borders/for_game").get(key)
	return own if own is String else Prefs.read("borders/for_system").get(system, NONE)


## `id` "" makes a game follow its system again.
static func choose(system: String, key: String, id: String) -> void:
	var where := "borders/for_system" if key == "" else "borders/for_game"
	var to: Dictionary = Prefs.read(where).duplicate()
	if id == "" or (key == "" and id == NONE):
		to.erase(system if key == "" else key)
	else:
		to[system if key == "" else key] = id
	Prefs.write(where, to)


# ---- for a game


## Where the finished border for this start is kept: `[picture, settings]`.
static func files(dir: String, id: String, system: String, size: Vector2i) -> Array[String]:
	var stem := "%s/borders/%s %s %dx%d v%d" % [dir, system, id.replace("/", " "), size.x, size.y, VERSION]
	return [stem + ".png", stem + MARK]


## Makes the border unless it is there already, and returns its settings file,
## or "" without one.
static func ready(dir: String, id: String, system: String, size: Vector2i) -> String:
	var f := files(dir, id, system, size)
	if id == NONE or not takes(system):
		return ""
	if SafeFile.is_there(f[0]) and SafeFile.is_there(f[1]):
		return f[1]
	var m := make(id, system, size)
	if m == null:
		return ""
	if not SafeFile.write(f[0], m.image.save_png_to_buffer()):
		return ""
	var w := m.window
	var text := "# game %d %d %d %d\noverlays = 1\noverlay0_overlay = \"%s\"\noverlay0_full_screen = true\noverlay0_descs = 0\n" % [w.position.x, w.position.y, w.size.x, w.size.y, f[0].get_file()]
	return f[1] if SafeFile.write_text(f[1], text) else ""


## RetroArch's settings for it.
static func settings(file: String) -> Dictionary:
	var w := FileAccess.get_file_as_string(file).get_slice("\n", 0).split(" ")
	if w.size() != 6:
		return {}
	return {
		"input_overlay": file, "input_overlay_enable": "true", "input_overlay_opacity": "1.0", "input_overlay_hide_in_menu": "true",
		"input_overlay_hide_when_gamepad_connected": "false", "video_scale_integer": "false", "aspect_ratio_index": "23",
		"custom_viewport_x": w[2], "custom_viewport_y": w[3], "custom_viewport_width": w[4], "custom_viewport_height": w[5],
		# Otherwise it moves the picture within the screen by itself.
		"video_viewport_bias_x": "0.0", "video_viewport_bias_y": "0.0",
	}


## What to set at this start. RetroArch keeps all settings when it ends, those
## for one game too. So what was there before the first border is noted, and
## comes back at the first start without one. While either file cannot be read or
## written all stays as it is: nothing else knows what the player had.
static func change(config: String, dir: String, file: String) -> Dictionary:
	var note := dir + "/before_border.cfg"
	var all: Variant = EmulatorFiles.text(config)
	if all == null:
		return {}
	var now := EmulatorFiles.values_in(all, USUAL.keys())
	var is_on: bool = String(now.get("input_overlay", "")).ends_with(MARK)
	if file != "":
		if not is_on:
			var before := USUAL.duplicate()
			before.merge(now, true)
			if not EmulatorFiles.write(note, "") or not EmulatorFiles.ini(note, {}, {"": before}):
				return {}
		return settings(file)
	if not is_on:
		return {}
	var noted: Variant = EmulatorFiles.text(note)
	if noted == null:
		return {}
	var back := USUAL.duplicate()
	back.merge(EmulatorFiles.values_in(noted, USUAL.keys()), true)
	return back


# ---- the picture


class Made:
	var image: Image
	## Where the game goes.
	var window: Rect2i


## The border for a screen of this size, or null when it is not here or broken.
## Slow for a community picture: for a worker, or just before a game.
static func make(id: String, system: String, size: Vector2i) -> Made:
	if not takes(system) or size.x < size.y or size.y < 100:
		return null
	var shape: Array = HANDHELD.get(system, [4.0 / 3, 0])
	var kind := id.get_slice("/", 0)
	if url(id) != "":
		return _fit(Art.decode(FileAccess.get_file_as_bytes(file_of(id))) if FileAccess.file_exists(file_of(id)) else null, shape[0], size)
	var colour := id.get_slice("/", 1)
	if not {"shell": BorderDrawing.SHELLS, "tv": BorderDrawing.TVS, "dots": DOTS}.get(kind, {}).has(colour):
		return null
	var m := Made.new()
	m.window = BorderDrawing.window(kind, size, shape[0], shape[1])
	m.image = Image.new()
	if m.image.load_svg_from_string(BorderDrawing.svg(kind, DOTS[colour] if kind == "dots" else colour, size, m.window)) != OK:
		return null
	return m


## A 16:9 picture on a screen of another shape. With a small opening there is
## enough around it to cut off. With a big one all there is to see is at the
## sides, so it stays whole and its edges go on above and below.
static func _fit(art: Image, aspect: float, size: Vector2i) -> Made:
	if art == null or art.is_empty():
		return null
	art.convert(Image.FORMAT_RGBA8)
	var open := opening(art)
	if open.size.x < art.get_width() / 8.0 or open.size.y < art.get_height() / 8.0:
		return null
	var full := open.size.y > art.get_height() * 0.75
	var by := Vector2(size) / Vector2(art.get_size())
	var scale := minf(by.x, by.y) if full else maxf(by.x, by.y)
	var px := Vector2i((Vector2(art.get_size()) * scale).round())
	art.resize(px.x, px.y, Image.INTERPOLATE_LANCZOS)
	var at := (size - px) / 2
	var m := Made.new()
	m.image = Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	m.image.blit_rect(art, Rect2i(Vector2i.ZERO, px), at)
	var hole := Rect2(Vector2(open.position) * scale + Vector2(at), Vector2(open.size) * scale)
	if at.y > 0:
		_go_on(m.image, at.y, px.y)
	# As much of the opening as the shape of the game's picture allows.
	var tall := minf(hole.size.y, hole.size.x / aspect)
	m.window = Rect2i(Vector2i((hole.get_center() - Vector2(tall * aspect, tall) / 2).round()), Vector2i(roundi(tall * aspect), roundi(tall)))
	return m


## Fills the strips above and below with the line at the edge.
static func _go_on(i: Image, top: int, tall: int) -> void:
	var wide := i.get_width()
	var line := {}
	for y: int in [top, top + tall - 1]:
		line[y] = i.get_region(Rect2i(0, y, wide, 1))
	for y in top:
		for pair: Vector2i in [Vector2i(top, top - 1 - y), Vector2i(top + tall - 1, top + tall + y)]:
			if pair.y < i.get_height():
				i.blit_rect(line[pair.x], Rect2i(0, 0, wide, 1), Vector2i(0, pair.y))


## The clear part in the middle of a border.
static func opening(i: Image) -> Rect2i:
	var mid := i.get_size() / 2
	if i.get_pixelv(mid).a > 0.5:
		return Rect2i()
	var far := func(step: Vector2i) -> Vector2i:
		var at := mid
		while Rect2i(Vector2i.ZERO, i.get_size()).has_point(at + step) and i.get_pixelv(at + step).a < 0.5:
			at += step
		return at
	var from := Vector2i(far.call(Vector2i.LEFT).x, far.call(Vector2i.UP).y)
	return Rect2i(from, Vector2i(far.call(Vector2i.RIGHT).x, far.call(Vector2i.DOWN).y) - from + Vector2i.ONE)
