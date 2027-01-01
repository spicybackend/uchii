class_name Handheld
## The handhelds Uchii can draw: what their extra buttons are called, and where
## they are. `left` is the one InputPlumber calls Guide, which opens Steam's
## menu, and `right` its QuickAccess.
##
## Places and names come from the makers' own guides, front view, looked at on
## 30 December 2026, and those after the ROG Xbox Ally on 2 January 2027. The
## order of the small buttons is the makers'.
## - Legion Go: download.lenovo.com/pccbbs/pubs/legion_go_8apu1/user_guide/en/index.html,
##   and Jordane's own.
## - Legion Go 2: download.lenovo.com/pccbbs/pubs/legion_go_8/user_guide/en/index.html
## - Legion Go S: download.lenovo.com/pccbbs/pubs/legion_go_s_8arp1/user_guide/en/go_s_win.html
##   and go_s_steam.html. Sold with Windows it has Legion L and R, with SteamOS
##   a Steam Key and a Quick Access Key. The model numbers do not tell them
##   apart: psref.lenovo.com (2 January 2027) lists both systems for 83L3 and
##   for 83N6. 83Q2 and 83Q3 are not there. Windows on it tells, Linux does not,
##   as a player can put it on either one.
## - ROG Ally: ASUS manual E25271, ROG Ally X: E25272 (dlcdnets.asus.com)
## - ROG Xbox Ally and Ally X: ASUS manual E27431
## - Steam Deck: steamdeck.com/en/tech/deck
## - MSI Claw: manuals MS-1T41 (A1M), MS-1T42_MS-1T52 (7 and 8 AI+), MS-1T8K (A8)
##   and MS-1T91 (8 EX AI+), all "_v1.0_English.pdf" in
##   download-2.msi.com/archive/mnu_exe/nb. The EX has the two the other way
##   round: Quick Settings on the left.
## - ZOTAC ZONE: zotac.com/download/mediadrivers/handheld/man/ZONE user manual_EN.pdf,
##   as web.archive.org kept it on 27 February 2026.
## - Acer Predator Atlas 8: quick start guide of the PA08-I51 (global-download.acer.com)
## - AYANEO AIR: ayaneo.com/article/217 names its buttons, but has no clear front
##   view, so it gets the plain drawing.
## Which button counts as what: InputPlumber 0.86.1, its capability maps aly1,
## aly2, claw1, claw2, zone_buttons, acer_atlas8_hid_type1 and aya3, and its
## drivers legion_go, legion_go_s and steam_deck. A third button, like HOME on
## the ZONE, is none of the two.

## How large the picture of one is.
const SIZE := Vector2(580, 270)

## What they are called. `both`: the two in a sentence. `bare`: the names stand
## without "The" in front, as in "Legion L opens".
const LEGION := {
	"both": "Legion L and Legion R", "bare": true,
	"buttons": {"left": "Legion L", "right": "Legion R"},
}
const SYSTEM := {
	"both": "the system buttons",
	"buttons": {"left": "Left system button", "right": "Right system button"},
}
const ALLY := {
	"both": "Command Center and Armoury Crate",
	"buttons": {"left": "Command Center button", "right": "Armoury Crate button"},
}
const XBOX_ALLY := {
	"both": "Xbox and Library",
	"buttons": {"left": "Xbox button", "right": "Library button"},
}
const DECK := {
	"both": "the Steam and Quick Access buttons",
	"buttons": {"left": "Steam button", "right": "Quick Access button"},
}
## With a large B the word stays, see `brief`: "MSI" or "Quick Settings" alone
## would be taken for something else.
const CLAW := {
	"both": "the MSI and Quick Settings buttons",
	"buttons": {"left": "MSI Button", "right": "Quick Settings Button"},
}
const CLAW_EX := {
	"both": "the Quick Settings and MSI buttons",
	"buttons": {"left": "Quick Settings Button", "right": "MSI Button"},
}
const ZONE := {
	"both": "the ZONE and MORE buttons",
	"buttons": {"left": "ZONE Button", "right": "MORE Button"},
}
const ATLAS := {
	"both": "the Home and PredatorSense buttons",
	"buttons": {"left": "Home Button", "right": "PredatorSense Button"},
}
const AYA := {
	"both": "the AYA and = buttons",
	"buttons": {"left": "AYA Button", "right": "= Button"},
}
## Where nobody looked: no sides, as they may both be on one.
const SOME := {
	"both": "the system buttons", "bare": true,
	"buttons": {"left": "System button 1", "right": "System button 2"},
}

## The other extra buttons: InputPlumber's word for each, and what is printed on
## it or what the maker calls it. Mostly on the back, M1 under the right hand.
## On the Legion Go M2 is at the side, and comes as a touch of the right stick,
## though InputPlumber also lists a RightPaddle3 there, which never comes.
const BACK_GO := {"LeftPaddle1": "Y1", "LeftPaddle2": "Y2", "RightPaddle1": "Y3", "RightPaddle2": "M3", "RightStickTouch": "M2"}
const BACK_GO_2 := {"LeftPaddle1": "Y1", "LeftPaddle2": "Y2", "RightPaddle1": "Y3", "RightPaddle2": "M3", "RightStickTouch": "M2", "LeftStickTouch": "M1", "Keyboard": "Desktop button", "QuickAccess2": "Page button"}
const BACK_GO_S := {"LeftPaddle1": "Y1", "RightPaddle1": "Y2"}
const BACK_DECK := {"LeftPaddle1": "L4", "LeftPaddle2": "L5", "RightPaddle1": "R4", "RightPaddle2": "R5"}
const BACK_TWO := {"LeftPaddle1": "M2", "RightPaddle1": "M1"}
const BACK_XBOX_ALLY := {"LeftPaddle1": "M2", "RightPaddle1": "M1", "Keyboard": "Command Center button"}
const BACK_ZONE := {"LeftPaddle1": "M2", "RightPaddle1": "M1", "QuickAccess2": "HOME Button"}
## On the top, beside LB and RB.
const BACK_AIR := {"LeftTop": "LC", "RightTop": "RC"}

## By InputPlumber's name. `models`: parts of what the computer itself says it
## or its mainboard is, for when that name is another one. `on_windows`: what the two are called
## on one that runs Windows. `switched`: the one called Quick Settings is the left
## one there, so the two do each other's work (Jordane, 2 January 2027: a button
## should do what its name says). See UchiiButton.switched.
const ALL := {
	"Lenovo Legion Go": {"name": "Legion Go", "models": ["83E1"], "called": LEGION, "shape": HandheldShapes.LEGION_GO, "back": BACK_GO},
	"Lenovo Legion Go 2": {"name": "Legion Go 2", "models": ["83N0", "83N1"], "called": LEGION, "shape": HandheldShapes.LEGION_GO_2, "back": BACK_GO_2},
	"Lenovo Legion Go S": {"name": "Legion Go S", "models": ["83L3", "83N6", "83Q2", "83Q3"], "called": SYSTEM, "on_windows": LEGION, "shape": HandheldShapes.LEGION_GO_S, "back": BACK_GO_S},
	"ASUS ROG Ally": {"name": "ROG Ally", "models": ["RC71L"], "called": ALLY, "shape": HandheldShapes.ROG_ALLY, "back": BACK_TWO},
	"ASUS ROG Ally X": {"name": "ROG Ally X", "models": ["RC72LA"], "called": ALLY, "shape": HandheldShapes.ROG_ALLY, "back": BACK_TWO},
	"ASUS ROG Xbox Ally": {"name": "ROG Xbox Ally", "models": ["RC73XA", "RC73YA"], "called": XBOX_ALLY, "shape": HandheldShapes.ROG_XBOX_ALLY, "back": BACK_XBOX_ALLY},
	"Steam Deck": {"name": "Steam Deck", "models": ["Jupiter", "Galileo"], "called": DECK, "shape": HandheldShapes.STEAM_DECK, "back": BACK_DECK},
	"MSI Claw": {"name": "MSI Claw", "models": ["MS-1T41"], "called": CLAW, "shape": HandheldShapes.MSI_CLAW, "back": BACK_TWO},
	"MSI Claw 7 AI+ A2VM": {"name": "MSI Claw 7 AI+", "models": ["MS-1T42"], "called": CLAW, "shape": HandheldShapes.MSI_CLAW, "back": BACK_TWO},
	"MSI Claw 8 AI+ A2VM": {"name": "MSI Claw 8 AI+", "models": ["MS-1T52"], "called": CLAW, "shape": HandheldShapes.MSI_CLAW, "back": BACK_TWO},
	"MSI Claw A8 BZ2EM": {"name": "MSI Claw A8", "models": ["MS-1T8K"], "called": CLAW, "shape": HandheldShapes.MSI_CLAW, "back": BACK_TWO},
	"MSI Claw 8 EX AI+ CG3EM": {"name": "MSI Claw 8 EX AI+", "models": ["MS-1T91"], "called": CLAW_EX, "switched": true, "shape": HandheldShapes.MSI_CLAW_EX, "back": BACK_TWO},
	"Zotac Zone": {"name": "ZOTAC ZONE", "models": ["G0A1W", "G1A1W"], "called": ZONE, "shape": HandheldShapes.ZOTAC_ZONE, "back": BACK_ZONE},
	"Acer Atlas 8": {"name": "Predator Atlas 8", "models": ["F900_PTG"], "called": ATLAS, "shape": HandheldShapes.PREDATOR_ATLAS, "back": BACK_TWO},
	"AYANEO Air": {"name": "AYANEO AIR", "models": [], "called": AYA, "shape": HandheldShapes.PLAIN, "back": BACK_AIR},
}
## A longer name would push the rest off the title.
const LONGEST := 22

static var _board: Variant = null


## `names`: what InputPlumber calls the controllers with these buttons. `model`:
## what the computer calls itself. `mainboard`: what that is called, as MSI,
## ZOTAC and Acer are known by it. The answer has `name`, `called` and `shape`.
static func of(names: Array, model: String, mainboard := board(), system := OS.get_name()) -> Dictionary:
	var id := _find(names, model + "\n" + mainboard)
	if id != "":
		var out: Dictionary = ALL[id]
		return out.merged({"called": out.on_windows}, true) if system == "Windows" and out.has("on_windows") else out
	var name_ := str(names[0]).strip_edges() if not names.is_empty() else ""
	return {"name": name_ if name_ != "" and name_.length() <= LONGEST else "handheld", "called": SOME, "shape": HandheldShapes.PLAIN}


## The name of the mainboard, on Linux. Windows has it in the registry, like the
## model (HKLM\HARDWARE\DESCRIPTION\System\BIOS), which nobody reads yet.
static func board() -> String:
	if _board == null:
		var f := FileAccess.open("/sys/devices/virtual/dmi/id/board_name", FileAccess.READ)
		_board = f.get_line().strip_edges() if f else ""
	return _board


## Its key in ALL, or "".
static func _find(names: Array, model: String) -> String:
	for one: String in names:
		if ALL.has(one):
			return one
	for one: String in ALL:
		if ALL[one].models.any(func(code: String) -> bool: return model.contains(code)):
			return one
	return ""


static func title(device: Dictionary) -> String:
	return "Buttons on your " + device.name


## The four by name, for a card.
static func short(device: Dictionary, id: String) -> String:
	return {"view": "View", "menu": "Menu"}[id] if id in ["view", "menu"] else brief(device.called.buttons[id])


## The same to begin a sentence with: "Legion L", "The Library button".
static func in_words(device: Dictionary, id: String) -> String:
	if id in ["view", "menu"] or device.called.get("bare", false):
		return short(device, id)
	var name_: String = device.called.buttons[id]
	return "The " + (name_.left(1).to_lower() + name_.substr(1) if name_.begins_with("Left") or name_.begins_with("Right") else name_)


## "Library", not "Library button". Only a name can do without that word.
static func brief(button: String) -> String:
	return button if button.contains("system") else button.trim_suffix(" button")


## What the maker calls a back button or another extra one, like "Y1". `capability`: InputPlumber's
## word for it, like "LeftPaddle1". "" for one nobody looked up.
static func back_name(device: Dictionary, capability: String) -> String:
	return device.get("back", {}).get(capability.trim_prefix("Gamepad:Button:"), "")
