class_name WiiControls
## Which controller a Wii game gets, and which button on the player's own does
## what on it. WiiSetup writes it for Dolphin, WiiPage shows it.
##
## Each kind has every button of the real one once. `usual` is where Uchii puts
## it, "" for nowhere. How others do it was looked up on 30 December 2026
## (Batocera, RetroBat, EmuDeck, RetroDECK), see NOTES.md.

## The kind for all Wii games, "" while nobody chose one. That is not the same
## as the first kind: then Uchii leaves alone what was set inside Dolphin.
const KIND := "wii/controller"
## `{ key of a game: kind }`.
const FOR_GAME := "wii/for_game"
## `{ kind: { id: place } }`, all of a kind once one of its buttons was changed.
const BUTTONS := "wii/buttons"

const FIRST := "nunchuk"
## What the player set inside Dolphin, see WiiSetup.
const OWN := "own"
const NAMES := {
	"nunchuk": "Wii Remote and Nunchuk", "sideways": "Wii Remote sideways", "classic": "Classic Controller", "gamecube": "GameCube controller",
	OWN: "As set in Dolphin",
}
## For a menu, where there is less room.
const SHORT := {"nunchuk": "Remote and Nunchuk", "sideways": "Remote sideways", "classic": "Classic Controller", "gamecube": "GameCube controller", OWN: "As set in Dolphin"}

## What Dolphin calls the buttons of any gamepad, by their place. The first ten
## are named as in ButtonIcons.
const PRESSED := {
	"bottom": "`Button S`", "right": "`Button E`", "left": "`Button W`", "top": "`Button N`", "lb": "`Shoulder L`", "rb": "`Shoulder R`", "lt": "`Trigger L`", "rt": "`Trigger R`",
	"view": "Back", "menu": "Start", "l3": "`Thumb L`", "r3": "`Thumb R`",
}
## And what has four directions: up, down, left, right.
const WAYS := {
	"ls": ["`Left Y+`", "`Left Y-`", "`Left X-`", "`Left X+`"],
	"rs": ["`Right Y+`", "`Right Y-`", "`Right X-`", "`Right X+`"],
	"dpad": ["`Pad N`", "`Pad S`", "`Pad W`", "`Pad E`"],
	"dpad_ls": ["`Pad N` | `Left Y+`", "`Pad S` | `Left Y-`", "`Pad W` | `Left X-`", "`Pad E` | `Left X+`"],
}
const FOUR := ["/Up", "/Down", "/Left", "/Right"]
const TILT := ["/Forward", "/Backward", "/Left", "/Right"]

## `[id, name, keys in Dolphin's file, usual]`. With `/` at the end of a key the
## four directions follow. A name in one or two signs is what is printed on the
## real one.
const TABLES := {
	# The right stick points at the screen, and the trigger is one there too.
	"nunchuk": [
		["a", "A", ["Buttons/A"], "bottom"], ["b", "B", ["Buttons/B"], "rt"], ["1", "1", ["Buttons/1"], "left"], ["2", "2", ["Buttons/2"], "top"],
		["c", "C", ["Nunchuk/Buttons/C"], "lb"], ["z", "Z", ["Nunchuk/Buttons/Z"], "lt"],
		["minus", "Minus", ["Buttons/-"], "view"], ["plus", "Plus", ["Buttons/+"], "menu"], ["home", "Home", ["Buttons/Home"], "r3"],
		["shake", "Shake the Remote", ["Shake/X", "Shake/Y", "Shake/Z"], "right"], ["shake_nunchuk", "Shake the Nunchuk", ["Nunchuk/Shake/X", "Nunchuk/Shake/Y", "Nunchuk/Shake/Z"], ""],
		["stick", "Nunchuk stick", ["Nunchuk/Stick/"], "ls"], ["point", "Point at the screen", ["IR/"], "rs"], ["dpad", "D-pad", ["D-Pad/"], "dpad"],
	],
	# For games that are held like a gamepad: jump and run are 2 and 1, under
	# one thumb. Shaking and tilting are for the first fingers, so both thumbs
	# can stay where they are. Not RT for shaking: held with another button it
	# fast forwards.
	"sideways": [
		["2", "2", ["Buttons/2"], "bottom"], ["1", "1", ["Buttons/1"], "left"], ["a", "A", ["Buttons/A"], "right"], ["b", "B", ["Buttons/B"], "top"],
		["shake", "Shake", ["Shake/X", "Shake/Y", "Shake/Z"], "rb"],
		["minus", "Minus", ["Buttons/-"], "view"], ["plus", "Plus", ["Buttons/+"], "menu"], ["home", "Home", ["Buttons/Home"], "r3"],
		["tilt_left", "Tilt left", ["Tilt/Left"], "lt"], ["tilt_right", "Tilt right", ["Tilt/Right"], "rt"],
		["dpad", "D-pad", ["D-Pad/"], "dpad_ls"], ["tilt", "Tilt any way", ["Tilt/"], "rs"],
	],
	# By place, not by letter: a is on the right there, as on every controller
	# of Nintendo's, and as Uchii has it for the other systems.
	"classic": [
		["a", "a", ["Classic/Buttons/A"], "right"], ["b", "b", ["Classic/Buttons/B"], "bottom"], ["x", "x", ["Classic/Buttons/X"], "top"], ["y", "y", ["Classic/Buttons/Y"], "left"],
		["l", "L", ["Classic/Triggers/L", "Classic/Triggers/L-Analog"], "lt"], ["r", "R", ["Classic/Triggers/R", "Classic/Triggers/R-Analog"], "rt"],
		["zl", "ZL", ["Classic/Buttons/ZL"], "lb"], ["zr", "ZR", ["Classic/Buttons/ZR"], "rb"],
		["minus", "Minus", ["Classic/Buttons/-"], "view"], ["plus", "Plus", ["Classic/Buttons/+"], "menu"], ["home", "Home", ["Classic/Buttons/Home"], "r3"],
		["ls", "Left stick", ["Classic/Left Stick/"], "ls"], ["rs", "Right stick", ["Classic/Right Stick/"], "rs"], ["dpad", "D-pad", ["Classic/D-Pad/"], "dpad"],
	],
	# Where they are on the real one, around a large A.
	"gamecube": [
		["a", "A", ["Buttons/A"], "bottom"], ["b", "B", ["Buttons/B"], "left"], ["x", "X", ["Buttons/X"], "right"], ["y", "Y", ["Buttons/Y"], "top"],
		["l", "L", ["Triggers/L", "Triggers/L-Analog"], "lt"], ["r", "R", ["Triggers/R", "Triggers/R-Analog"], "rt"], ["z", "Z", ["Buttons/Z"], "rb"], ["start", "Start", ["Buttons/Start"], "menu"],
		["stick", "Control stick", ["Main Stick/"], "ls"], ["c", "C stick", ["C-Stick/"], "rs"], ["dpad", "D-pad", ["D-Pad/"], "dpad"],
	],
}
## What else Dolphin has to know about a kind.
const REST := {
	"nunchuk": {"Source": "1", "Extension": "Nunchuk"},
	"sideways": {"Source": "1", "Extension": "None", "Options/Sideways Wiimote": "True"},
	"classic": {"Source": "1", "Extension": "Classic"},
	"gamecube": {},
}


# ---- which kind


## The choice for all Wii games, or for one game, "" when there is none.
static func chosen(game := "") -> String:
	var kind: Variant = Prefs.read(KIND) if game == "" else Prefs.read(FOR_GAME).get(game, "")
	return kind if kind is String and NAMES.has(kind) else ""


## `kind` "": for one game the same as for all.
static func choose(kind: String, game := "") -> void:
	if game == "":
		Prefs.write(KIND, kind)
		return
	var all: Dictionary = Prefs.read(FOR_GAME).duplicate()
	if kind == "":
		all.erase(game)
	else:
		all[game] = kind
	Prefs.write(FOR_GAME, all)


## What a game starts with. "" when nobody chose anything for it.
static func wanted(game: String) -> String:
	var own := chosen(game) if game != "" else ""
	return own if own != "" else chosen()


# ---- which button


static func is_ways(entry: Array) -> bool:
	return entry[2][0].ends_with("/")


static func entry(kind: String, id: String) -> Array:
	for e: Array in TABLES[kind]:
		if e[0] == id:
			return e
	return []


static func usual(kind: String) -> Dictionary:
	var out := {}
	for e: Array in TABLES[kind]:
		out[e[0]] = e[3]
	return out


## `{ id: place }`, "" for nowhere. What makes no sense in the player's choices
## counts as nowhere, and a button does one thing only.
static func places(kind: String) -> Dictionary:
	var out := usual(kind)
	var saved: Variant = Prefs.read(BUTTONS).get(kind)
	if not saved is Dictionary:
		return out
	var taken := []
	for e: Array in TABLES[kind]:
		# One this version has and the one that saved it had not.
		var at: Variant = saved.get(e[0], e[3] if e[3] not in saved.values() else "")
		var is_good: bool = at is String and (WAYS if is_ways(e) else PRESSED).has(at) and at not in taken
		out[e[0]] = at if is_good else ""
		if is_good:
			taken.append(at)
	return out


## The places for directions this kind has: the D-pad and the left stick can be
## one.
static func place_of_way(kind: String, way: String) -> String:
	return "dpad_ls" if way != "rs" and "dpad_ls" in usual(kind).values() else way


## Puts a button somewhere else. What was there gets the old place. Returns its
## id, or "".
static func give(kind: String, id: String, place: String) -> String:
	var now := places(kind)
	var other: Variant = now.find_key(place)
	if other != null and other != id:
		now[other] = now[id]
	now[id] = place
	_keep(kind, now)
	return other if other != null and other != id else ""


## Uchii's buttons count from now on, whatever is in Dolphin's file.
static func take(kind: String) -> void:
	_keep(kind, places(kind))


static func _keep(kind: String, now: Dictionary) -> void:
	var all: Dictionary = Prefs.read(BUTTONS).duplicate()
	all[kind] = now
	Prefs.write(BUTTONS, all)


static func reset(kind: String) -> void:
	var all: Dictionary = Prefs.read(BUTTONS).duplicate()
	all.erase(kind)
	Prefs.write(BUTTONS, all)


static func is_changed(kind: String) -> bool:
	return places(kind) != usual(kind)


## The player chose the buttons of this kind in Uchii.
static func is_taken(kind: String) -> bool:
	return Prefs.read(BUTTONS).has(kind)


# ---- for Dolphin


## What stands in its file for this kind, without the controller's name.
static func section(kind: String) -> Dictionary:
	var out: Dictionary = REST[kind].duplicate()
	var now := places(kind)
	for e: Array in TABLES[kind]:
		var at: String = now[e[0]]
		if at == "":
			continue
		for key: String in e[2]:
			if not is_ways(e):
				_add(out, key, PRESSED[at])
				continue
			var ways := TILT if key == "Tilt/" else FOUR
			for i in 4:
				_add(out, key.trim_suffix("/") + ways[i], WAYS[at][i])
	out["Rumble/Motor"] = "Motor"
	return out


## Two buttons can do the same, as for tilting to the left.
static func _add(to: Dictionary, key: String, what: String) -> void:
	to[key] = what if not to.has(key) else "%s | %s" % [to[key], what]
