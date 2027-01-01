class_name ExtraButtons
## What the two extra buttons of a handheld, and View and Menu, are for. The
## player can swap them, see ButtonMap; then the names on screen have to be
## those of the buttons that really do it. That is so only for the handheld's
## own controls: another controller keeps its buttons.

const UNKNOWN := "?"
## The buttons that trade places.
const PARTNER := {"view": "left", "menu": "right", "left": "view", "right": "menu"}
## What a button can do, in words. Never only "Menu": that is a button too.
const WORDS := {
	"menu": "Uchii's menu", "quick": "Uchii's quick settings", "steam": "Steam's menu", "steam_quick": "Steam's quick access",
	"view": "The game's View", "start": "The game's Menu", "own": "The game's or Steam's",
}

## The handheld with these buttons, see Handheld, or empty when there is none.
static var device := {}
## The maker the handheld's controls seem to be from, see ButtonMap.pretends.
static var looks_like := UNKNOWN
## InputPlumber did not take the last change. Then what counts is how the
## buttons still are, not what the player chose.
static var failed := false
static var sits_swapped := false


static func is_swapped() -> bool:
	return not device.is_empty() and ButtonIcons.is_own() and (sits_swapped if failed else Prefs.read("controls/swap_legion"))


## The two by name, for SpeedUp.names.
static func names() -> Array:
	return device.called.buttons.values() if not device.is_empty() else []


## The button to press for "menu" or "quick" in Uchii, in words.
static func word(action: String) -> String:
	if not is_swapped():
		return ButtonIcons.word(Pad.PLACES[action])
	if Prefs.read("controls/own_menus"):
		return ButtonIcons.word({"menu": "view", "quick": "menu"}[action])
	# View and Menu are Steam's now.
	return device.called.buttons[{"menu": "right", "quick": "left"}[action]]


## The same for Look.glyph.
static func mark(action: String) -> String:
	if not is_swapped():
		return ButtonIcons.mark(Pad.PLACES[action])
	if Prefs.read("controls/own_menus"):
		return ButtonIcons.mark({"menu": "view", "quick": "menu"}[action])
	return Handheld.brief(word(action))


## What each of the four does, `[in Uchii, in games]`, as in WORDS. `ours`: the
## two extra ones open Uchii's menus while it shows. `over`: Uchii's quick
## settings open over games. Only about games that Uchii started.
static func does(ours: bool, over: bool, swapped: bool) -> Dictionary:
	var built := {
		"view": ["quick", "view"], "menu": ["menu", "start"],
		"left": ["menu" if ours else "steam", "steam"],
		"right": ["quick" if ours else "steam_quick", "quick" if over else "steam_quick"],
	}
	var out := {}
	for id: String in built:
		out[id] = built[PARTNER[id] if swapped else id]
	return out


## One of the four in a sentence, for when it is pressed.
static func sentence(name_: String, what: Array) -> String:
	var here: String = WORDS[what[0]]
	if what[0] == what[1]:
		return "%s opens %s, in games too." % [name_, here]
	if what[1] in ["view", "start"]:
		return "%s opens %s. In games it is %s." % [name_, here, WORDS[what[1]].replace("The", "the")]
	return "%s opens %s. In games it opens %s." % [name_, here, WORDS[what[1]]]


## The one of the four that sent `e`, or "". `swapped`: how the buttons are now.
## While they are being looked at, ButtonMap gives each a sign of its own.
static func pressed_by(e: InputEvent, swapped: bool) -> String:
	var id: String = {"steam": "left"}.get(SpeedUp.held_by(e), SpeedUp.held_by(e))
	return PARTNER[id] if swapped and id != "" else id
