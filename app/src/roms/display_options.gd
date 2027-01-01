class_name DisplayOptions
## What the Display page can change for each emulator, in the words of the page
## and in those of the emulator. All values are text, as they are kept in the
## settings and go to the panel and back.
##
## Names of settings and their numbers were read in the source of each emulator,
## see NOTES.md.

const EFFECTS := {"id": "effect", "icon": "television-simple", "text": "Screen effect"}
const SHAPES := {"id": "shape", "icon": "frame-corners", "text": "Shape"}
const SHARP := {"id": "resolution", "icon": "arrows-out", "text": "Resolution"}

## `values`: `[value, words]`, from the least to the most. `usual`: what the
## emulator has when nobody ever chose. `at`: section and key in its settings.
## `live`: there is a way to change it while a game runs. `says`: for the player.
const ALL := {
	"retroarch": [
		{"is": EFFECTS, "values": [["", "None"], ["Smooth", "Smooth"], ["Handheld-screen", "Handheld"], ["Old-TV", "Old TV"]], "usual": "", "live": true,
			"says": "Handheld looks like the small screen of the time, Old TV like a television."},
		{"is": SHAPES, "values": [["22", "As the console"], ["0", "4:3"], ["1", "16:9"], ["24", "Fill the screen"]], "usual": "22", "at": ["", "aspect_ratio_index"],
			"says": "As the console shows a game the way it was made."},
		{"is": {"id": "pixels", "icon": "grid-four", "text": "Whole pixels only"}, "values": [["false", "Off"], ["true", "On"]], "usual": "false", "at": ["", "video_scale_integer"],
			"says": "Keeps the lines of a game even. The picture gets a little smaller."},
	],
	"pcsx2": [
		{"is": SHARP, "values": [["1", "1x"], ["2", "2x, 720p"], ["3", "3x, 1080p"], ["4", "4x, 1440p"], ["5", "5x"], ["6", "6x, 4K"], ["8", "8x"]], "usual": "1", "at": ["EmuCore/GS", "upscale_multiplier"], "live": true},
		{"is": SHAPES, "values": [["Auto 4:3/3:2", "Automatic"], ["4:3", "4:3"], ["16:9", "16:9"], ["Stretch", "Fill the screen"]], "usual": "Auto 4:3/3:2", "at": ["EmuCore/GS", "AspectRatio"], "live": true,
			"says": "Most games were made for 4:3. In 16:9 they look wider than they should."},
		{"is": EFFECTS, "values": [["0", "None"], ["1", "Scanlines"], ["5", "Old TV"]], "usual": "0", "at": ["EmuCore/GS", "TVShader"], "live": true,
			"says": "Scanlines and Old TV look like the televisions of that time."},
		{"is": {"id": "flicker", "icon": "film-strip", "text": "Flicker fix"}, "values": [["0", "Automatic"], ["1", "Off"], ["4", "Sharp"], ["6", "Soft"], ["8", "Mixed"]], "usual": "0", "at": ["EmuCore/GS", "deinterlace_mode"], "live": true,
			"says": "Automatic is best for most games. Try another when the picture shakes."},
	],
	"dolphin": [
		{"is": SHARP, "values": [["1", "1x"], ["2", "2x, 720p"], ["3", "3x, 1080p"], ["4", "4x, 1440p"], ["5", "5x"], ["6", "6x, 4K"]], "usual": "1", "at": ["Settings", "InternalResolution"], "live": true},
		{"is": SHAPES, "values": [["0", "Automatic"], ["2", "4:3"], ["1", "16:9"], ["3", "Fill the screen"]], "usual": "0", "at": ["Settings", "AspectRatio"], "live": true,
			"says": "Automatic takes the shape the game asks for."},
		{"is": {"id": "edges", "icon": "drop-half", "text": "Smooth edges"}, "values": [["1", "Off"], ["2", "2x"], ["4", "4x"], ["8", "8x"]], "usual": "1", "at": ["Settings", "MSAA"],
			"says": "Takes the steps out of slanted lines. More of it makes games slower."},
		{"is": EFFECTS, "values": [["", "None"], ["crt_pi", "Scanlines"], ["crt_lottes_fast", "Old TV"]], "usual": "", "at": ["Enhancements", "PostProcessingShader"],
			"says": "Scanlines and Old TV look like the televisions of that time."},
	],
	"ppsspp": [
		{"is": SHARP, "values": [["0", "As the screen"], ["1", "1x"], ["2", "2x, 544p"], ["3", "3x, 816p"], ["4", "4x, 1088p"], ["5", "5x"], ["6", "6x"]], "usual": "0", "at": ["Graphics", "InternalResolution"]},
		{"is": EFFECTS, "values": [["", "None"], ["CRT", "Old TV"]], "usual": "", "at": ["PostShaderList", "PostShader1"]},
		{"is": {"id": "textures", "icon": "sparkle", "text": "Smoother textures"}, "values": [["1", "Off"], ["2", "2x"], ["3", "3x"]], "usual": "1", "at": ["Graphics", "TexScalingLevel"]},
	],
	"melonds": [
		{"is": {"id": "large", "icon": "arrows-down-up", "text": "Large screen"}, "values": [["0", "Both the same"], ["1", "Top"], ["2", "Bottom"]], "usual": "0", "at": ["Instance0.Window0", "ScreenSizing"], "live": true,
			"says": "With one large screen you can swap the two while you play."},
		{"is": {"id": "first", "icon": "swap", "text": "Screens"}, "values": [["false", "Top first"], ["true", "Bottom first"]], "usual": "false", "at": ["Instance0.Window0", "ScreenSwap"], "live": true,
			"says": "Which of the two screens comes first, from above or from the left."},
		{"is": {"id": "layout", "icon": "squares-four", "text": "Layout"}, "values": [["0", "Above each other"], ["2", "Side by side"]], "usual": "0", "at": ["Instance0.Window0", "ScreenLayout"],
			"says": "Side by side makes both screens larger on a wide display."},
		{"is": SHARP, "values": [["1", "1x"], ["2", "2x"], ["3", "3x"], ["4", "4x"], ["6", "6x"], ["8", "8x"]], "usual": "1", "at": ["3D.GL", "ScaleFactor"]},
	],
	"azahar": [
		{"is": {"id": "layout", "icon": "squares-four", "text": "Layout"}, "values": [["0", "Above each other"], ["1", "One screen"], ["2", "One large"], ["3", "Side by side"]], "usual": "0", "at": ["Layout", "layout_option"], "live": true,
			"says": "Layouts: above each other, one screen, one large, side by side."},
		{"is": {"id": "large", "icon": "arrows-down-up", "text": "Large screen"}, "values": [["false", "Top"], ["true", "Bottom"]], "usual": "false", "at": ["Layout", "swap_screen"], "live": true,
			"says": "Bottom puts the touch screen where the top one was."},
		{"is": SHARP, "values": [["0", "As the screen"], ["1", "1x"], ["2", "2x, 480p"], ["3", "3x, 720p"], ["4", "4x, 960p"], ["5", "5x, 1200p"], ["6", "6x, 1440p"]], "usual": "1", "at": ["Renderer", "resolution_factor"]},
		{"is": {"id": "textures", "icon": "sparkle", "text": "Smoother textures"}, "values": [["0", "Off"], ["2", "Soft"], ["4", "Clear"]], "usual": "0", "at": ["Renderer", "texture_filter"],
			"says": "Draws the surfaces in a game with more detail. It can make games slower."},
	],
	"cemu": [
		{"is": SHAPES, "values": [["0", "As the console"], ["1", "Fill the screen"]], "usual": "0", "at": ["Graphic", "FullscreenScaling"]},
		{"is": {"id": "scaling", "icon": "drop-half", "text": "Scaling"}, "values": [["3", "Hard pixels"], ["0", "Soft"], ["2", "Smooth"]], "usual": "2", "at": ["Graphic", "UpscaleFilter"]},
	],
}

## The cores of RetroArch that can draw sharper: what each calls its settings
## file, the setting, and its values.
const CORES := {
	"mednafen_psx_hw": {"file": "Beetle PSX HW", "key": "beetle_psx_hw_internal_resolution", "usual": "1x(native)", "values": [["1x(native)", "1x"], ["2x", "2x"], ["4x", "4x"], ["8x", "8x"]]},
	"mupen64plus_next": {"file": "Mupen64Plus-Next", "key": "mupen64plus-43screensize", "usual": "640x480", "values": [["320x240", "1x, 240p"], ["640x480", "2x, 480p"], ["960x720", "3x, 720p"], ["1280x960", "4x, 960p"], ["1920x1440", "6x, 1440p"]]},
	"flycast": {"file": "Flycast", "key": "reicast_internal_resolution", "usual": "640x480", "values": [["640x480", "1x, 480p"], ["960x720", "1.5x, 720p"], ["1280x960", "2x, 960p"], ["1920x1440", "3x, 1440p"], ["2560x1920", "4x"]]},
}

## What makes these change nothing at once needs saying once for each.
const STAYS := {
	"ppsspp": "To change these right away, open the PPSSPP menu and choose Settings.",
	"cemu": "Cemu takes no changes while a game runs. Its resolution comes from graphic packs, in the Cemu menu under Options.",
}


## Those of an emulator, in the order of the page.
static func of(choice: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for one: Dictionary in ALL.get(Emulators.program_of(choice), []):
		var o: Dictionary = one.duplicate()
		o.merge(one["is"])
		o.erase("is")
		out.append(o)
	var core: Dictionary = CORES.get(choice.trim_prefix("ra:"), {}) if choice.begins_with("ra:") else {}
	if not core.is_empty():
		# Its values mean nothing to another core.
		var o := {"id": "resolution " + choice.trim_prefix("ra:"), "values": core.values, "usual": core.usual, "at": ["", core.key], "core": core.file}
		o.merge(SHARP)
		out.insert(1, o)
	return out


static func one(choice: String, id: String) -> Dictionary:
	for o in of(choice):
		if o.id == id:
			return o
	return {}


static func is_sharpness(o: Dictionary) -> bool:
	return o.id.begins_with(SHARP.id)


## Null when nobody can say, and other values than ours come from the
## emulator's own menu.
static func words(o: Dictionary, value: Variant) -> String:
	for v: Array in o["values"]:
		if value != null and v[0] == value:
			return v[1]
	if value is String and is_sharpness(o) and value.is_valid_float():
		return value.trim_suffix(".0") + "x"
	return "Your own"


static func has(o: Dictionary, value: Variant) -> bool:
	return o["values"].any(func(v: Array) -> bool: return v[0] == value)


## The value `by` steps on from there, which can be one that is not ours.
static func next(o: Dictionary, value: Variant, by: int, round_ := false) -> String:
	var all: Array = o["values"].map(func(v: Array) -> String: return v[0])
	var at := all.find(value)
	if at < 0 and value is String and value.is_valid_float():
		# The nearest one that way, for a resolution set in the emulator.
		var above := all.filter(func(v: String) -> bool: return v.to_float() > value.to_float())
		if by > 0 and not above.is_empty():
			return above[0]
		return all[maxi(0, all.size() - above.size() - 1)]
	if at < 0:
		return all[0]
	return all[posmod(at + by, all.size()) if round_ else clampi(at + by, 0, all.size() - 1)]


## The line at the bottom of the page.
static func says(choice: String, o: Dictionary, value: Variant) -> String:
	if STAYS.has(choice):
		return STAYS[choice]
	if is_sharpness(o):
		var first: bool = value == o["values"][0][0]
		return ("1x is what the console had. Go higher for a sharper picture." if value == "1" or first else "%s is sharper than the console was. If the game slows down, go one lower." % words(o, value).get_slice(",", 0))
	return o.get("says", "")
