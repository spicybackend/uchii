class_name Themes
## The themes, and what the player set for each: every theme has its own
## settings, kept in its own part of the settings file.

## `modes`: "light", "dark" or both. With one there is nothing to choose.
## `accent`: whether the player can change the colour of the selection ring.
const ALL := {
	"pocket": {"name": "Pocket", "modes": ["light", "dark"], "accent": true},
}
const MODE_NAMES := {"auto": "Follows the time", "light": "Light", "dark": "Dark"}
## Each with a shade for light and one for dark. The first three are the colours
## of Uchii itself, see design/brand.pen.
const ACCENTS := {
	"pool blue": [Color("#0AA5DE"), Color("#4CCBF5")],
	"lamp amber": [Color("#FFB21A"), Color("#FFC44D")],
	"garden lime": [Color("#A3D62F"), Color("#B9E457")],
	"orange": [Color("#F2683C"), Color("#FF8A5C")],
	"red": [Color("#DC3F4D"), Color("#FF7580")],
	"pink": [Color("#E0559A"), Color("#FF8CC3")],
	"purple": [Color("#8A5CD6"), Color("#B894FF")],
}
## Two of them are too pale for thin lines on a light background. Those lines
## are drawn in a deeper shade.
const LINES := {"lamp amber": Color("#E08E00"), "garden lime": Color("#74AB16")}
## Accents of 0.1.0 that are gone, and what took their place.
const REPLACED := {"blue": "pool blue", "green": "garden lime"}
const CUSTOM := "custom"

## An accent being tried out, before the player keeps it.
static var trying: Variant = null


static func current() -> String:
	var t: String = Prefs.read("look/theme")
	return t if ALL.has(t) else ALL.keys()[0]


static func read(key: String) -> Variant:
	var v: Variant = Prefs.read("theme_%s/%s" % [current(), key])
	return REPLACED.get(v, v) if key == "accent" else v


static func write(key: String, value: Variant) -> void:
	Prefs.write("theme_%s/%s" % [current(), key], value)


static func has_modes() -> bool:
	return ALL[current()].modes.size() > 1


static func next_mode() -> void:
	var order := MODE_NAMES.keys()
	write("mode", order[(order.find(read("mode")) + 1) % order.size()])


static func wants_dark() -> bool:
	if not has_modes():
		return ALL[current()].modes[0] == "dark"
	match read("mode"):
		"light": return false
		"dark": return true
	return SystemStatus.is_evening()


static func accent_name() -> String:
	var a: String = read("accent")
	return title(a if ACCENTS.has(a) or a == CUSTOM else ACCENTS.keys()[0])


static func title(accent: String) -> String:
	return accent.left(1).to_upper() + accent.substr(1)


static func custom() -> Color:
	return Color.from_string(read("custom"), Color("#8A5CD6"))


## Puts the colours in place that everything draws with.
static func apply(dark: bool) -> void:
	var c: Dictionary = (Look.DARK if dark else Look.LIGHT).duplicate()
	if ALL[current()].accent:
		var a: Variant = trying if trying != null else read("accent")
		if a is Color:
			c.accent = visible_on(a, c.bg)
		elif a == CUSTOM:
			c.accent = visible_on(custom(), c.bg)
		elif ACCENTS.has(a):
			c.accent = ACCENTS[a][1 if dark else 0]
		c.line = LINES[a] if a is String and LINES.has(a) and not dark else c.accent
	Look.c = c
	Look.on_accent = Look.INK if contrast(Look.INK, c.accent) >= contrast(Color.WHITE, c.accent) else Color.WHITE


## `color`, made darker or lighter as far as needed to stand out from `back`.
static func visible_on(color: Color, back: Color) -> Color:
	var to := Color.BLACK if back.get_luminance() > 0.5 else Color.WHITE
	for i in 20:
		var c := color.lerp(to, i * 0.05)
		if contrast(c, back) >= 2.2:
			return c
	return to


## From 1 (the same) to 21 (black on white).
static func contrast(a: Color, b: Color) -> float:
	var l := [a, b].map(func(c: Color) -> float:
		var s := c.srgb_to_linear()
		return 0.2126 * s.r + 0.7152 * s.g + 0.0722 * s.b + 0.05)
	return maxf(l[0], l[1]) / minf(l[0], l[1])
