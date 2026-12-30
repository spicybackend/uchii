class_name ButtonIcons
## What is printed on the buttons, for each kind of controller. Godot numbers
## the face buttons by where they are, on Nintendo's too, so each kind only
## needs its own names for the same places.

const AUTO := "auto"
const NAMES := {"auto": "Automatic", "xbox": "Xbox", "playstation": "PlayStation", "nintendo": "Nintendo", "deck": "Steam Deck"}
const WORDS := {
	"xbox": {"bottom": "A", "right": "B", "left": "X", "top": "Y", "lb": "LB", "rb": "RB", "lt": "LT", "rt": "RT", "view": "View", "menu": "Menu"},
	"playstation": {"bottom": "Cross", "right": "Circle", "left": "Square", "top": "Triangle", "lb": "L1", "rb": "R1", "lt": "L2", "rt": "R2", "view": "Create", "menu": "Options"},
	"nintendo": {"bottom": "B", "right": "A", "left": "Y", "top": "X", "lb": "L", "rb": "R", "lt": "ZL", "rt": "ZR", "view": "Minus", "menu": "Plus"},
	"deck": {"bottom": "A", "right": "B", "left": "X", "top": "Y", "lb": "L1", "rb": "R1", "lt": "L2", "rt": "R2", "view": "View", "menu": "Menu"},
}
## Buttons with a sign on them instead of letters. The font has only some of
## these signs, so all are icons.
const SIGNS := {"Cross": "x", "Circle": "circle", "Square": "square", "Triangle": "triangle", "Minus": "minus", "Plus": "plus", "View": "copy", "Menu": "list", "Options": "list"}
## The colours of the face buttons, when the player wants them. A Switch has
## none, so Nintendo's are those of the Super Famicom, and a Steam Deck has
## those of the first Steam Controller. A little lighter than the real ones, to
## be read on Look.c.button.
const COLOURS := {
	"xbox": {"bottom": Color("#7FD45E"), "right": Color("#FF8C82"), "left": Color("#62B9FF"), "top": Color("#FFD24D")},
	"playstation": {"bottom": Color("#A6C8FF"), "right": Color("#FF8C8A"), "left": Color("#F79AD6"), "top": Color("#53DDB2")},
	"nintendo": {"bottom": Color("#FFD24D"), "right": Color("#FF8C82"), "left": Color("#7FD45E"), "top": Color("#7DB4FF")},
	"deck": {"bottom": Color("#7FD45E"), "right": Color("#FF8C82"), "left": Color("#62B9FF"), "top": Color("#FFD24D")},
}
## Enough of them to tell the kinds apart.
const SAMPLE := ["bottom", "right", "left", "top", "lb", "lt", "menu"]

const VALVE := 0x28de
const MAKERS := {0x054c: "playstation", 0x057e: "nintendo", 0x045e: "xbox"}
## For controllers by others, and where only the name is known.
const HINTS := {
	"playstation": ["playstation", "dualsense", "dualshock", "ps3", "ps4", "ps5"],
	"nintendo": ["nintendo", "switch", "joy-con", "joycon"],
	"xbox": ["xbox"],
}
## What Valve calls the two Steam Decks.
const DECKS := ["Jupiter", "Galileo"]

## The kind of the controller used last, or "" when there was none yet.
static var _seen := ""
## Who made that one: "playstation", "nintendo", "xbox", or "" for others.
static var _maker := ""
static var _model: Variant = null


## The kind to show now.
static func now() -> String:
	var wanted: String = Prefs.read("controls/icons")
	if WORDS.has(wanted):
		return wanted
	return _seen if _seen != "" else kind_of("", {}, model())


## The choice in the settings. One this version does not know is Automatic.
static func chosen() -> String:
	var wanted: String = Prefs.read("controls/icons")
	return wanted if WORDS.has(wanted) else AUTO


## Another controller is used. True when the buttons look different now.
static func notice(name: String, info: Dictionary) -> bool:
	var was := [now(), ExtraButtons.is_swapped()]
	_seen = kind_of(name, info, model())
	_maker = maker_of(name, info)
	return [now(), ExtraButtons.is_swapped()] != was


## The controls of the handheld itself are used, or nothing yet. InputPlumber
## makes them look like a controller of some maker, so another one is known by
## not looking like that. An own controller of the same kind cannot be told
## apart.
static func is_own() -> bool:
	return _is_own_maker(_maker)


## The same for the controller with this number, used last or not.
static func is_own_pad(device: int) -> bool:
	return _is_own_maker(maker_of(Input.get_joy_name(device), Input.get_joy_info(device)))


static func _is_own_maker(maker: String) -> bool:
	return maker == "" or ExtraButtons.looks_like in [ExtraButtons.UNKNOWN, maker]


static func maker_of(name: String, info: Dictionary) -> String:
	var maker := int(info.get("vendor_id", 0))
	if MAKERS.has(maker):
		return MAKERS[maker]
	var lower := name.to_lower()
	for kind: String in HINTS:
		if HINTS[kind].any(func(hint: String) -> bool: return lower.contains(hint)):
			return kind
	return ""


## Steam Input puts a controller of its own in between, but SDL passes on who
## made the real one, if Steam says so. A Steam Deck's own controls, and those
## Steam says nothing about, are Valve's. Other handhelds can look like that
## too, and have the letters of an Xbox controller, so `model` has to be a Deck.
static func kind_of(name: String, info: Dictionary, model: String) -> String:
	var maker := maker_of(name, info)
	if maker != "":
		return maker
	# Steam leaves some names untranslated, like "#SettingsController_...".
	var unnamed := name == "" or name.begins_with("#")
	return "deck" if model in DECKS and (int(info.get("vendor_id", 0)) == VALVE or unnamed) else "xbox"


## The model of this computer, on Linux.
static func model() -> String:
	if _model == null:
		var f := FileAccess.open("/sys/devices/virtual/dmi/id/product_name", FileAccess.READ)
		_model = f.get_line().strip_edges() if f else ""
	return _model


## The button at `place` in words, for a sentence or a setting.
static func word(place: String, kind := now()) -> String:
	return WORDS[kind].get(place, "")


## The same for Look.glyph: letters, or "icon:" and the name of one.
static func mark(place: String, kind := now()) -> String:
	var text := word(place, kind)
	return "icon:" + SIGNS[text] if SIGNS.has(text) else text


## The colour of what `mark` gave, white for the buttons that have none.
static func colour(what: String, kind := now()) -> Color:
	for place: String in COLOURS[kind]:
		if mark(place, kind) == what:
			return COLOURS[kind][place]
	return Color.WHITE


static func sample(kind: String) -> Array:
	return SAMPLE.map(func(place: String) -> String: return mark(place, kind))
