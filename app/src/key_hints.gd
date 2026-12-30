class_name KeyHints
## The keys of a keyboard, for the hints. Once the player uses one, every hint
## for a button shows the key instead, whatever is chosen under Button icons:
## that is about controllers. Pad says when.

## Short, as printed on most keyboards. Others go by Godot's own name.
const SHORT := {KEY_ESCAPE: "Esc", KEY_PAGEUP: "PgUp", KEY_PAGEDOWN: "PgDn", KEY_EQUAL: "+", KEY_MINUS: "-"}
## In a sentence there is room.
const WORDS := {KEY_PAGEUP: "Page Up", KEY_PAGEDOWN: "Page Down"}
## The font's own are too small to be seen on a key.
const SIGNS := {"+": "plus", "-": "minus"}
## What Look.glyph knows a key by.
const MARK := "key:"

const TALL := 26.0
const LEAST := 28.0
## The front of the key, below its top.
const LIP := 3

## The keyboard is what the player uses now.
static var on := false


## The key that does `action`: the first one in Pad.KEYS.
static func key_of(action: String) -> Key:
	for key: Key in Pad.KEYS:
		if Pad.KEYS[key] == action:
			return key
	return KEY_NONE


static func short(action: String) -> String:
	var key := key_of(action)
	return SHORT.get(key, OS.get_keycode_string(key))


static func word(action: String) -> String:
	return WORDS.get(key_of(action), short(action))


## For Look.glyph.
static func mark(action: String) -> String:
	return MARK + short(action)


## With these held it is a shortcut of the system or of Steam. Some handhelds
## send such for their own buttons.
static func is_shortcut(e: InputEventKey) -> bool:
	return e.ctrl_pressed or e.alt_pressed or e.meta_pressed


## Drawn like a key: less round than a button, with its front below.
static func cap(text: String, fill: Color, ink: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var b := Look.box(fill, 7)
	b.border_color = fill.lerp(ink, 0.4)
	b.border_width_bottom = LIP
	b.content_margin_left = 7
	b.content_margin_right = 7
	b.content_margin_top = 0
	b.content_margin_bottom = LIP
	p.add_theme_stylebox_override("panel", b)
	p.custom_minimum_size = Vector2(LEAST, TALL)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if SIGNS.has(text):
		var i := Look.icon(SIGNS[text], 14, ink)
		i.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		p.add_child(i)
		return p
	var l := Look.label(text, 14, 900, ink)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p
