class_name Shortcuts
## Buttons that do something in an emulated game without our quick settings: one
## to hold, and one more for each of the three. The emulators watch for fast
## forward themselves, see SpeedUp. A state is saved and loaded by Uchii, see
## StateButtons, so it is always in the slot the quick settings show.

const HOLD := "controls/fast_with"
const KEYS := {"fast": "controls/fast_button", "save": "controls/save_button", "load": "controls/load_button"}
## The buttons for these at first.
const STATES := {"save": "x", "load": "y"}
## Nobody chose anything: they are on where a game never sees the button that is
## held. View and Menu are the game's too, so there the player has to want it.
const USUAL := "usual"
const OFF := "off"
## Where to look for a button nothing else has.
const FREE := {"fast": ["rt", "rb", "lb", "a", "b", "x", "y"], "save": ["x", "y", "rb", "lb", "rt", "b", "a"], "load": ["y", "x", "rb", "lb", "rt", "b", "a"]}
## These emulators cannot keep a button from the game while another is held.
const LETS_THROUGH := ["pcsx2", "melonds"]
const NAMES := {"fast": "Fast forward", "save": "Save state", "load": "Load state"}
const FOR := {"fast": "for fast forward", "save": "for saving", "load": "for loading"}


## `{ with, fast, save, load }`: the button to hold, what SpeedUp.chosen gives,
## and the buttons for states, "" for off. `right`: see there.
static func chosen(right: bool) -> Dictionary:
	var with: String = Prefs.read(HOLD)
	var out := {"with": "view" if with == "right" and not right else with, "fast": SpeedUp.chosen(right), "save": "", "load": ""}
	for what: String in STATES:
		out[what] = _state_button(what, out)
	return out


## Fast forward goes first: it was there before the others.
static func _state_button(what: String, c: Dictionary) -> String:
	var fast: String = c.fast.get("button", "")
	var own: String = Prefs.read(KEYS[what])
	var other: String = Prefs.read(KEYS["load" if what == "save" else "save"])
	if own == USUAL:
		return STATES[what] if c.with == "right" and fast not in STATES.values() and other != STATES[what] else ""
	return own if SpeedUp.BUTTONS.has(own) and own not in [fast, c.save] else ""


## Only what this emulator can do. `with` is "" when nothing is left.
static func here(c: Dictionary, choice: String) -> Dictionary:
	var id := Emulators.program_of(choice)
	var is_ours := Emulators.ALL.has(id) and Emulators.uses_ours(id)
	var out := {"with": "", "fast": c.fast if is_ours and id in SpeedUp.KNOWN_BY else {}, "save": "", "load": ""}
	for what: String in STATES:
		if is_ours and InGame.ALL.get(id, {}).has(what):
			out[what] = c[what]
	if not used(out).is_empty():
		out.with = c.with
	return out


## The buttons that do something together with the one that is held.
static func used(c: Dictionary) -> Array:
	return [c.fast.get("button", ""), c.save, c.load].filter(func(b: String) -> bool: return b != "")


## The buttons of `c` that save and load.
static func states(c: Dictionary) -> Array:
	return STATES.keys().map(func(what: String) -> String: return c[what]).filter(func(b: String) -> bool: return b != "")


## Which of the three has this button now, or "".
static func owner_of(button: String, c: Dictionary) -> String:
	for what: String in KEYS:
		if (c.fast.get("button", "") if what == "fast" else c[what]) == button:
			return what
	return ""


## Which state `e` is about, or "".
static func state_of(e: InputEvent, c: Dictionary) -> String:
	for what: String in STATES:
		if c.get(what, "") != "" and SpeedUp.is_pressed(e, c[what]):
			return what
	return ""


# ---- choosing


## One button to hold for all three. What was on with the old one stays on.
static func hold(with: String, right: bool) -> void:
	var before := chosen(right)
	Prefs.write(HOLD, with)
	var now := chosen(right)
	for what: String in STATES:
		if before[what] != "" and now[what] == "":
			Prefs.write(KEYS[what], before[what])


static func choose(what: String, with: String, button: String, right: bool) -> void:
	hold(with, right)
	Prefs.write(KEYS[what], button)


## With its own button, or a free one if something else has that by now.
static func turn_on(what: String, right: bool) -> void:
	Prefs.remove(KEYS[what])
	var c := chosen(right)
	if c[what] == "":
		_take_free(what, FREE[what][0], used(c))


static func turn_off(what: String) -> void:
	Prefs.write(KEYS[what], OFF)


## Goes on to the next way of fast forward. Off gives its button away.
static func next_fast(right: bool) -> void:
	var all := SpeedUp.HOW.keys()
	var how: String = all[(all.find(Prefs.read("controls/fast_how")) + 1) % all.size()]
	var c := chosen(right)
	if c.fast.is_empty():
		_take_free("fast", Prefs.read(KEYS.fast), [c.save, c.load])
	Prefs.write("controls/fast_how", how)


static func _take_free(what: String, first: String, taken: Array) -> void:
	for button: String in [first] + FREE[what]:
		if button not in taken:
			if Prefs.read(KEYS[what]) != button:
				Prefs.write(KEYS[what], button)
			return


# ---- in words


## The emulators in which a state can be saved this way: those that can do it
## from the quick settings.
static func where() -> String:
	var all := InGame.ALL.keys().filter(func(id: String) -> bool: return InGame.ALL[id].has("save")).map(func(id: String) -> String: return Emulators.ALL[id].name)
	return ", ".join(all.slice(0, -1)) + " and " + all[-1]


## What a game still gets when `button` is pressed for a state. It never sees the
## button beside the screen, but View and Menu are its own too.
static func also_hears(with: String, button: String, called: Dictionary) -> String:
	var names := " and ".join(LETS_THROUGH.map(func(id: String) -> String: return Emulators.ALL[id].name))
	if with == "right":
		return "In %s the game reacts to %s too." % [names, SpeedUp.button_name(button)]
	return "The game reacts to %s too, and in %s also to %s." % [Handheld.brief(called[with]), names, SpeedUp.button_name(button)]


## `called`: see SpeedUp.names.
static func words(what: String, c: Dictionary, called: Dictionary) -> String:
	var button: String = c.fast.get("button", "") if what == "fast" else c[what]
	return "Off" if button == "" else "%s + %s" % [Handheld.brief(called[c.with]), SpeedUp.button_name(button)]


## For the quick settings over a game, short enough for one line there. `alone`:
## there RT fast forwards by itself.
static func reminder(c: Dictionary, called: Dictionary, alone: bool) -> String:
	var parts := []
	var first := ""
	if not c.fast.is_empty():
		var does := "fast forward" + ("" if c.fast.how == "hold" else " on/off")
		if alone:
			first = "%s alone: %s. " % [ButtonIcons.word("rt"), does]
		else:
			parts.append("%s %s" % [SpeedUp.button_name(c.fast.button), does])
	for what: String in STATES:
		if c[what] != "":
			parts.append("%s %s" % [SpeedUp.button_name(c[what]), what])
	return first.strip_edges() if parts.is_empty() else first + "Hold %s: %s." % [Handheld.brief(called[c.with]), ", ".join(parts)]
