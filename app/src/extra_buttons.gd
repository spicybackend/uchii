class_name ExtraButtons
## What the two extra buttons of a handheld, and View and Menu, are for. The
## player can swap them, see ButtonMap; then the names on screen have to be
## those of the buttons that really do it. That is so only for the handheld's
## own controls: another controller keeps its buttons.

const UNKNOWN := "?"

## What to call the two, like "Legion buttons", or "" when there are none.
static var here := ""
## The maker the handheld's controls seem to be from, see ButtonMap.pretends.
static var looks_like := UNKNOWN


static func is_swapped() -> bool:
	return here != "" and ButtonIcons.is_own() and Prefs.read("controls/swap_legion")


## One of the two by name. `side`: "Left" or "Right".
static func one(side: String) -> String:
	return side + " " + here.trim_suffix("s")


## The button to press for "menu" or "quick" in Uchii, in words.
static func word(action: String) -> String:
	if not is_swapped():
		return ButtonIcons.word(Pad.PLACES[action])
	if Prefs.read("controls/own_menus"):
		return ButtonIcons.word({"menu": "view", "quick": "menu"}[action])
	# View and Menu are Steam's now.
	return one({"menu": "Right", "quick": "Left"}[action])


## The same for Look.glyph.
static func mark(action: String) -> String:
	if not is_swapped():
		return ButtonIcons.mark(Pad.PLACES[action])
	if Prefs.read("controls/own_menus"):
		return ButtonIcons.mark({"menu": "view", "quick": "menu"}[action])
	return word(action).trim_suffix(" button")


## What the four do: `[id, icon, name, what for]` each, as rows of a menu.
## `over_games`: Uchii's quick settings can open there.
static func rows(over_games: bool) -> Array:
	var view := ButtonIcons.word("view")
	var menu := ButtonIcons.word("menu")
	var ours: bool = Prefs.read("controls/own_menus")
	# In Uchii and in a game, by what the button counts as.
	var does := {
		"view": ["Quick settings", view], "menu": ["Menu", menu],
		"left": ["Menu" if ours else "Steam menu", "Steam menu"],
		"right": ["Quick settings" if ours else "Steam quick access", "Quick settings" if over_games else "Steam quick access"],
	}
	var swap := is_swapped()
	var out := []
	for b: Array in [["view", "copy", view, "left"], ["menu", "list", menu, "right"], ["left", "squares-four", one("Left"), "view"], ["right", "squares-four", one("Right"), "menu"]]:
		var d: Array = does[b[3] if swap else b[0]]
		out.append([b[0], b[1], b[2], d[0] if d[0] == d[1] else "%s, in games: %s" % d])
	return out


## Said below the title of the settings while they are swapped.
static func note(fast: String) -> String:
	if not is_swapped():
		return ""
	var out := "Swapped: %s opens Uchii's menu, and %s its quick settings." % [word("menu"), word("quick")]
	return out if fast == "Off" else out + " To fast forward, hold %s." % fast.replace(" + ", " and press ")
