class_name UchiiButton
## The one button that opens the quick settings, in Uchii and over a game, and
## that is held for shortcuts. The player picks it; what the others do follows
## from that and is shown, never asked. Nothing in here knows a page.
##
## The handheld's own controls have one choice, as InputPlumber can give a
## button another task there. A connected controller has one of its own, as
## nobody can keep a press of it from the game.

## The handheld's: one of FOUR, one of BACKS, PanelHold.BOTH, or OFF.
const HANDHELD := "controls/uchii_button"
## Of every controller without a choice of its own: BOTH, GUIDE or OFF.
const OTHERS := "controls/uchii_button_others"
## `{ "2dc8:3106": { "name", "use" } }`, by maker and product. `use` is as
## above, or KEY and the number the kernel, or Windows, has for a button.
const PADS := "controls/uchii_button_pads"
const KEYS := [HANDHELD, OTHERS, PADS]
## In the player's file once what older versions had was carried over.
const CARRIED := "uchii_button_carried"

const OFF := PanelHold.OFF
const KEY := "key:"
const FOUR := ["left", "menu", "view", "right"]
## What InputPlumber calls them.
const CAPABILITY := {"left": "Guide", "menu": "Start", "view": "Select", "right": "QuickAccess"}
const BACKS := ["LeftPaddle1", "LeftPaddle2", "LeftPaddle3", "RightPaddle1", "RightPaddle2", "RightPaddle3"]
## M2 of a Legion Go. Elsewhere that is a thumb resting on the stick.
const SIDE := "RightStickTouch"
const HAS_SIDE := ["Lenovo Legion Go", "Lenovo Legion Go 2"]

## What each button does for a choice, `[in Uchii, in games]`, as in
## ExtraButtons.WORDS. View and Menu of the game are never lost: where Uchii
## takes one of them, the button beside the screen is that one now.
const DOES := {
	"right": {"left": ["menu", "steam"], "menu": ["menu", "start"], "view": ["quick", "view"], "right": ["quick", "quick"]},
	"left": {"left": ["quick", "quick"], "menu": ["menu", "start"], "view": ["quick", "view"], "right": ["menu", "steam"]},
	"menu": {"left": ["quick", "view"], "menu": ["quick", "quick"], "view": ["menu", "steam"], "right": ["menu", "start"]},
	"view": {"left": ["quick", "view"], "menu": ["menu", "steam"], "view": ["quick", "quick"], "right": ["menu", "start"]},
	"back": {"left": ["menu", "steam"], "menu": ["menu", "start"], "view": ["quick", "view"], "right": ["quick", "steam_quick"], "back": ["quick", "quick"]},
	"off": {"left": ["steam", "steam"], "menu": ["menu", "start"], "view": ["quick", "view"], "right": ["steam_quick", "steam_quick"]},
}
## In games that Uchii did not start, and where it cannot open over them. Those
## who traded places stay that way, or the hands had to learn both.
const ELSEWHERE := {"left": "steam", "menu": "start", "view": "view", "right": "steam_quick", "back": "own"}
const ELSEWHERE_TRADED := {"left": "view", "menu": "steam_quick", "view": "steam", "right": "start"}

## The back buttons of this handheld, once they are known.
static var backs: Array = []
## The button for quick settings is the left one on this handheld, see
## Handheld.ALL. Set by ButtonMap before it makes the first map.
static var switched := false


# ---- what was chosen


## Of the two beside the screen, until the player chooses.
static func usual() -> String:
	return "left" if switched else "right"


## Nothing is kept until the player chooses, so "" is the usual one.
static func on_handheld() -> String:
	return valid(Prefs.read(HANDHELD))


## One from a newer version, or from another handheld, is the usual one.
static func valid(choice: String) -> String:
	if choice in FOUR or choice in [OFF, PanelHold.BOTH]:
		return choice
	return choice if is_back(choice) and (backs.is_empty() or choice in backs) else usual()


static func others() -> String:
	var now: String = Prefs.read(OTHERS)
	return now if now in [PanelHold.BOTH, PanelHold.GUIDE, OFF] else PanelHold.BOTH


## Of the controller with this maker and product. "" is one nobody can tell.
static func of_pad(id: String) -> String:
	var one: Variant = Prefs.read(PADS).get(id)
	var use: Variant = one.get("use") if one is Dictionary else null
	return use if use is String and (use in [PanelHold.BOTH, PanelHold.GUIDE, OFF] or key_of(use) >= 0) else others()


static func has_own(id: String) -> bool:
	return Prefs.read(PADS).has(id)


## `use`: "" to do as all others.
static func choose_for(id: String, name: String, use: String) -> void:
	var all: Dictionary = Prefs.read(PADS).duplicate(true)
	if use == "":
		all.erase(id)
	else:
		all[id] = {"name": name, "use": use}
	if all.is_empty():
		Prefs.remove(PADS)
	else:
		Prefs.write(PADS, all)


## The number of the button, or -1 when `use` is none of these.
static func key_of(use: String) -> int:
	return int(use.trim_prefix(KEY)) if use.begins_with(KEY) and use.trim_prefix(KEY).is_valid_int() else -1


## `what`: BOTH, GUIDE, or KEY and a number. `is_own`: on the handheld itself.
static func opens(what: String, is_own: bool, id: String) -> bool:
	return on_handheld() == what if is_own else of_pad(id) == what


## Somebody has to listen to connected controllers: during a game to all that
## can open something, and while Uchii shows only to those with a button that
## Uchii would not hear otherwise.
static func wants(is_own: bool, id: String, in_game: bool) -> bool:
	if is_own:
		return in_game and on_handheld() == PanelHold.BOTH
	return of_pad(id) != OFF if in_game else key_of(of_pad(id)) >= 0


## A controller has a button that Uchii hears only by itself.
static func has_keys() -> bool:
	return Prefs.read(PADS).keys().any(func(id: Variant) -> bool: return key_of(of_pad(str(id))) >= 0)


## Something can open over a game without the handheld's own button.
static func is_any(has_handheld: bool) -> bool:
	return others() != OFF or (has_handheld and on_handheld() == PanelHold.BOTH) or Prefs.read(PADS).keys().any(func(id: Variant) -> bool: return of_pad(str(id)) != OFF)


# ---- what follows on the handheld


static func is_back(choice: String) -> bool:
	return choice in BACKS or choice == SIDE


## Which row of DOES counts.
static func row(choice: String) -> String:
	return "back" if is_back(choice) else choice if DOES.has(choice) else OFF


## Uchii gives the handheld's buttons something to do.
static func is_mapped(choice: String) -> bool:
	return row(choice) != OFF


## There is something to change in the handheld's own map. Where the two are
## switched that is so without a Uchii button as well.
static func needs_map(choice: String) -> bool:
	return is_mapped(choice) or switched


## The pairs traded places.
static func is_traded(choice: String) -> bool:
	return choice in ["menu", "view"]


## `over`: Uchii can open over games here.
static func does(choice: String, over: bool) -> Dictionary:
	var out: Dictionary = DOES[row(choice)].duplicate(true)
	if switched and row(choice) in ["back", OFF]:
		var left: Array = out.left
		out.left = out.right
		out.right = left
	# Our map is not there then, unless they traded: so also a switched one does
	# what InputPlumber makes of it.
	if not over:
		for id: String in out:
			out[id][1] = (ELSEWHERE_TRADED if is_traded(choice) else ELSEWHERE)[id]
	return out


## InputPlumber's word for a button in DOES.
static func capability(id: String, choice: String) -> String:
	return choice if id == "back" else CAPABILITY[id]


## The back buttons among what InputPlumber says a handheld has.
static func backs_in(capabilities: String, name: String) -> Array:
	return (BACKS + ([SIDE] if name in HAS_SIDE else [])).filter(func(b: String) -> bool: return capabilities.contains("Gamepad:Button:%s\"" % b))


# ---- from older versions


## What six settings said before, `{ key without "controls/": value }`, as one
## choice for the handheld and one for the others. Gives only what the player
## chose. Once, when the file is read: see Prefs.
static func carried(old: Dictionary) -> Dictionary:
	var out := {}
	# A file changed by hand can hold anything, and comparing that fails.
	if is_same(old.get("swap_legion"), true):
		out[HANDHELD] = "menu"
	elif is_same(old.get("own_in_games"), false):
		out[HANDHELD] = PanelHold.BOTH if is_same(old.get("open_own"), PanelHold.BOTH) else OFF
	elif is_same(old.get("swap_legion"), false) or is_same(old.get("own_in_games"), true):
		# Said outright, and then it was the right one on every handheld.
		out[HANDHELD] = "right"
	if old.get("open_other") in [PanelHold.GUIDE, OFF]:
		out[OTHERS] = old.open_other
	# With View or Menu to hold, saving and loading were off until they were
	# wanted. They do not turn on by themselves now.
	if old.get("fast_with") in ["view", "menu"]:
		for key: String in ["save_button", "load_button"]:
			if is_same(old.get(key, "usual"), "usual"):
				out["controls/" + key] = "off"
	return out
