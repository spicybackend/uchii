class_name ExtraButtons
## What the buttons of this handheld are for, in words. The names on screen have
## to be those of the buttons that really do it, see UchiiButton and ButtonMap.
## That is so only for the handheld's own controls: another controller keeps its
## buttons.

const UNKNOWN := "?"
## What a button can do, in words. Never only "Menu": that is a button too.
const WORDS := {
	"menu": "Uchii's menu", "quick": "Quick settings", "steam": "Steam's menu", "steam_quick": "Steam's quick access",
	"view": "The game's View", "start": "The game's Menu", "own": "The game's or Steam's",
}

## The handheld with these buttons, see Handheld, or empty when there is none.
static var device := {}
## The maker the handheld's controls seem to be from, see ButtonMap.pretends.
static var looks_like := UNKNOWN
## InputPlumber did not take the last change. Then what counts is how the
## buttons still are, see ButtonMap.sits, not what the player chose.
static var failed := false
static var sits := UchiiButton.OFF


## The choice that counts for the controller in use: "off" for any that is not
## the handheld's own.
static func choice() -> String:
	if device.is_empty() or not ButtonIcons.is_own():
		return UchiiButton.OFF
	return UchiiButton.valid(sits) if failed else UchiiButton.on_handheld()


## The button to press for "menu" or "quick" in Uchii, in words.
static func word(action: String) -> String:
	var id := _button_for(action)
	return ButtonIcons.word(id) if id in ["view", "menu"] else name_of(id, device)


## The same for Look.glyph.
static func mark(action: String) -> String:
	var id := _button_for(action)
	return ButtonIcons.mark(id) if id in ["view", "menu"] else name_of(id, device)


static func _button_for(action: String) -> String:
	var now := choice()
	if action == "quick":
		return now if UchiiButton.is_mapped(now) else "view"
	return "view" if now == "menu" else "menu"


## The short name of a button on `of`: one of the four, or a back button.
static func name_of(id: String, of: Dictionary) -> String:
	return back_name(id, of) if UchiiButton.is_back(id) else ButtonIcons.word(id) if id in ["view", "menu"] else Handheld.short(of, id)


## What the maker calls it, where somebody looked that up.
static func back_name(capability: String, of: Dictionary) -> String:
	var name := Handheld.back_name(of, capability)
	return name if name != "" else "Back button"


## The game's View and Menu, by the name of the button that is each of them now,
## and "right", the Uchii button.
static func in_games(now: String, of: Dictionary) -> Dictionary:
	var is_traded := UchiiButton.is_traded(now)
	return {
		"view": name_of("left" if is_traded else "view", of), "menu": name_of("right" if is_traded else "menu", of),
		"right": name_of(now, of) if UchiiButton.is_mapped(now) else "Uchii button",
	}


## The same for the controller in use.
static func names() -> Dictionary:
	return in_games(choice(), device)


## The same to begin a sentence with.
static func in_words(id: String, of: Dictionary) -> String:
	return Handheld.in_words(of, id) if id in ["left", "right"] else name_of(id, of)


## One of the four in a sentence, for when it is pressed.
static func sentence(name_: String, what: Array) -> String:
	var here := _inside(what[0])
	if what[0] == what[1]:
		return "%s opens %s, in games too." % [name_, here]
	if what[1] in ["view", "start", "own"]:
		return "%s opens %s. In games it is %s." % [name_, here, WORDS[what[1]].replace("The", "the")]
	return "%s opens %s. In games it opens %s." % [name_, here, _inside(what[1])]


static func _inside(what: String) -> String:
	return "quick settings" if what == "quick" else WORDS[what]


## The button of the handheld that sent `e`, or "". Only while ButtonMap.finding.
static func pressed_by(e: InputEvent) -> String:
	if e is InputEventJoypadButton:
		return {JOY_BUTTON_BACK: "view", JOY_BUTTON_START: "menu"}.get(e.button_index, "")
	if e is InputEventKey and not e.echo:
		var at := ButtonMap.FIND_BACKS.find(e.physical_keycode)
		if at >= 0 and at < UchiiButton.backs.size():
			return UchiiButton.backs[at]
		return {KEY_F14: "left", KEY_F13: "right"}.get(e.physical_keycode, "")
	return ""
