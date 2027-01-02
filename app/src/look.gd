class_name Look
## Colours, type and small building blocks of the Pocket theme.

const LIGHT := {
	"bg": Color("#F6EFE9"), "panel": Color("#FFFDFB"), "well": Color("#EADFD6"),
	"text": Color("#3B2F33"), "muted": Color("#75636A"), "accent": Color("#0AA5DE"), "line": Color("#0AA5DE"), "good": Color("#4E9E5A"), "button": Color("#3B2F33"),
	"shadow": Color("#3B1F1426"),
	"tints": {
		"plain": Color("#FFFDFB"), "peach": Color("#FCDDCD"), "butter": Color("#FBE8C4"),
		"mint": Color("#D9EBD2"), "sky": Color("#D3E5F4"),
	},
}
const DARK := {
	"bg": Color("#1D1A20"), "panel": Color("#29252D"), "well": Color("#3B3540"),
	"text": Color("#F7EFEA"), "muted": Color("#B7A9B0"), "accent": Color("#4CCBF5"), "line": Color("#4CCBF5"), "good": Color("#7CC588"), "button": Color("#453E4A"),
	"shadow": Color("#00000059"),
	"tints": {
		"plain": Color("#29252D"), "peach": Color("#4B3029"), "butter": Color("#473A22"),
		"mint": Color("#2D402F"), "sky": Color("#293B4B"),
	},
}
## Text on the accent colour is this or white, see Themes.
const INK := Color("#2B1710")
## Dots behind the fact icons.
const BLUE := Color("#A9CDEB")
const AMBER := Color("#F7C98B")
const GREEN := Color("#BFDDB4")

static var c: Dictionary = LIGHT
static var on_accent := INK
static var _fonts := {}


static func font(weight: int) -> Font:
	if not _fonts.has(weight):
		var f := FontVariation.new()
		f.base_font = preload("res://fonts/Nunito.ttf")
		f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
		_fonts[weight] = f
	return _fonts[weight]


static func label(text: String, size: int, weight := 800, color: Color = c.text) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(weight))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func icon(name: String, size: float, color: Color = c.text) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load("res://icons/%s.svg" % name)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(size, size)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.modulate = color
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


static func box(color: Color, radius: float, shadow := 0) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = color
	b.set_corner_radius_all(int(radius))
	b.corner_detail = 12
	if shadow > 0:
		b.shadow_color = c.shadow
		b.shadow_size = shadow
		b.shadow_offset = Vector2(0, 4)
	return b


## The ring round the tile or cover the player is on.
static func ring(radius: float, hollow := false) -> StyleBoxFlat:
	var b := box(c.panel, radius)
	b.draw_center = not hollow
	b.border_color = c.accent
	b.set_border_width_all(6)
	# The line shade, so that the glow of a pale colour shows too.
	b.shadow_color = Color(c.line, 0.35)
	b.shadow_size = 10
	return b


## The back of a row in a list, with the ring when the player is on it.
static func row_box(on: bool) -> StyleBoxFlat:
	var b := box(c.well if on else Color(c.well, 0.0), 22)
	b.content_margin_left = 18
	b.content_margin_right = 20
	# Else the ring counts as room around the row, and one with a tall slider in
	# it grows when the player gets there.
	b.content_margin_top = 0
	b.content_margin_bottom = 0
	if on:
		b.border_color = c.line
		b.set_border_width_all(4)
	return b


## A rounded bar that holds `items` in a row.
static func pill(items: Array, height := 46.0, color: Color = c.panel, left := 16, right := 16, gap := 10) -> PanelContainer:
	var p := PanelContainer.new()
	var b := box(color, height / 2)
	b.content_margin_left = left
	b.content_margin_right = right
	p.add_theme_stylebox_override("panel", b)
	p.custom_minimum_size.y = height
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", gap)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(row)
	for i: Control in items:
		row.add_child(i)
	return p


## A controller button, with a mark from ButtonIcons: round for a sign or one
## letter, wider for LT, RB and so on. L and R are shoulder buttons too. Or a
## key, see KeyHints. HintButton keeps one up to date.
static func glyph(mark: String, fill: Color = c.text, ink: Color = c.bg, kind := "") -> PanelContainer:
	if mark.begins_with(KeyHints.MARK):
		return KeyHints.cap(mark.trim_prefix(KeyHints.MARK), fill, ink)
	if Prefs.read("controls/icons_colour"):
		# The same dark button everywhere, so that every colour can be read.
		fill = c.button
		ink = ButtonIcons.colour(mark, kind if kind != "" else ButtonIcons.now())
	var is_sign := mark.begins_with("icon:")
	var is_round := is_sign or (mark.length() < 2 and mark not in ["L", "R"])
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(fill, 13 if is_round else 9))
	p.custom_minimum_size = Vector2(26 if is_round else 36, 26)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_sign:
		var i := icon(mark.trim_prefix("icon:"), 15, ink)
		i.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		p.add_child(i)
		return p
	var l := label(mark, 14, 900, ink)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if mark.length() > 2:
		# A name needs some room beside it.
		var b: StyleBoxFlat = p.get_theme_stylebox("panel")
		b.content_margin_left = 8
		b.content_margin_right = 8
	p.add_child(l)
	return p


static func fact(icon_name: String, text: String, dot: Color) -> PanelContainer:
	var d := PanelContainer.new()
	var b := box(dot, 16)
	b.set_content_margin_all(6)
	d.add_theme_stylebox_override("panel", b)
	d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	d.add_child(icon(icon_name, 20, Color("#2B2024")))
	return pill([d, label(text, 17)], 46, c.panel, 7, 18, 10)
