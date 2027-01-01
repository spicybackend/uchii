class_name Handheld
## The handhelds Uchii can draw: what their extra buttons are called, and where
## they are. `left` is the one InputPlumber calls Guide, which opens Steam's
## menu, and `right` its QuickAccess.
##
## Places and names come from the makers' own guides, front view, looked at on
## 30 December 2026. The shapes are ours, and only as close as a small drawing
## needs. The order of the small buttons is the makers'.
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
## Which button counts as what: InputPlumber's capability maps aly1 and aly2.

## Everything below is in a picture of this size.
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
## Where nobody looked: no sides, as they may both be on one.
const SOME := {
	"both": "the system buttons", "bare": true,
	"buttons": {"left": "System button 1", "right": "System button 2"},
}

## `body`: the big parts, each with the radius of its corners, clockwise from
## the top left. `keys`: the four this is about. `ways`: the line to each, from
## the side it comes from. `cards`: which are named on which side, from the top.
const LEGION_GO := {
	"body": [[Rect2(92, 10, 396, 246), [10, 10, 10, 10]], [Rect2(0, 0, 96, 270), [46, 8, 12, 54]], [Rect2(484, 0, 96, 270), [8, 46, 54, 12]]],
	"screen": Rect2(108, 24, 364, 218),
	"round": [[Vector2(34, 66), 21], [Vector2(513, 118), 21], [Vector2(542, 44), 8.5], [Vector2(524, 62), 8.5], [Vector2(560, 62), 8.5], [Vector2(542, 80), 8.5]],
	"cross": Rect2(38, 90, 48, 48),
	"soft": [Rect2(492, 150, 58, 56)],
	"keys": {"left": Rect2(58, 17, 28, 16), "menu": Rect2(50, 164, 30, 14), "view": Rect2(50, 196, 30, 14), "right": Rect2(494, 17, 28, 16)},
	"ways": {"left": [Vector2(58, 25)], "menu": [Vector2(50, 171)], "view": [Vector2(50, 203)], "right": [Vector2(522, 25)]},
	"cards": [["left", "menu", "view"], ["right"]],
}
const LEGION_GO_2 := {
	"body": [[Rect2(108, 29, 364, 238), [8, 8, 8, 8]], [Rect2(32, 30, 80, 236), [40, 6, 6, 48]], [Rect2(468, 30, 80, 236), [6, 40, 48, 6]]],
	"screen": Rect2(124, 43, 332, 208),
	"round": [[Vector2(58, 90), 18], [Vector2(495, 134), 18], [Vector2(516, 70), 8], [Vector2(501, 86), 8], [Vector2(531, 86), 8], [Vector2(516, 102), 8]],
	"cross": Rect2(58, 116, 44, 44),
	"soft": [Rect2(474, 164, 42, 42), Rect2(70, 172, 20, 9), Rect2(70, 195, 20, 9)],
	"keys": {"left": Rect2(87, 45, 20, 12), "view": Rect2(87, 63, 20, 12), "right": Rect2(473, 45, 20, 12), "menu": Rect2(473, 63, 20, 12)},
	"ways": {"left": [Vector2(97, 8), Vector2(97, 45)], "view": [Vector2(81, 18), Vector2(81, 69), Vector2(87, 69)], "right": [Vector2(483, 8), Vector2(483, 45)], "menu": [Vector2(500, 18), Vector2(500, 69), Vector2(493, 69)]},
	"cards": [["left", "view"], ["right", "menu"]],
}
const LEGION_GO_S := {
	"body": [[Rect2(22, 34, 536, 232), [70, 70, 96, 96]]],
	"screen": Rect2(136, 50, 308, 198),
	"round": [[Vector2(80, 94), 19], [Vector2(477, 148), 19], [Vector2(504, 77), 8], [Vector2(488, 94), 8], [Vector2(520, 94), 8], [Vector2(504, 111), 8]],
	"cross": Rect2(73, 125, 44, 44),
	"soft": [Rect2(466, 180, 22, 22)],
	"keys": {"left": Rect2(110, 57, 20, 12), "view": Rect2(110, 76, 20, 12), "right": Rect2(450, 57, 20, 12), "menu": Rect2(450, 76, 20, 12)},
	"ways": {"left": [Vector2(120, 8), Vector2(120, 57)], "view": [Vector2(104, 18), Vector2(104, 82), Vector2(110, 82)], "right": [Vector2(460, 8), Vector2(460, 57)], "menu": [Vector2(476, 18), Vector2(476, 82), Vector2(470, 82)]},
	"cards": [["left", "view"], ["right", "menu"]],
}
const ROG_ALLY := {
	"body": [[Rect2(20, 32, 540, 226), [78, 78, 104, 104]]],
	"screen": Rect2(142, 48, 296, 176),
	"round": [[Vector2(66, 78), 20], [Vector2(486, 128), 20], [Vector2(511, 53), 8.5], [Vector2(493, 72), 8.5], [Vector2(529, 72), 8.5], [Vector2(511, 91), 8.5]],
	"cross": Rect2(76, 102, 46, 46),
	"soft": [],
	"keys": {"view": Rect2(114, 61, 20, 12), "left": Rect2(114, 82, 20, 12), "menu": Rect2(446, 61, 20, 12), "right": Rect2(446, 82, 20, 12)},
	"ways": {"view": [Vector2(124, 8), Vector2(124, 61)], "left": [Vector2(100, 18), Vector2(100, 88), Vector2(114, 88)], "menu": [Vector2(456, 8), Vector2(456, 61)], "right": [Vector2(475, 18), Vector2(475, 88), Vector2(466, 88)]},
	"cards": [["view", "left"], ["menu", "right"]],
}
const ROG_XBOX_ALLY := {
	"body": [[Rect2(20, 32, 540, 226), [70, 70, 110, 110]]],
	"screen": Rect2(144, 48, 292, 172),
	"round": [[Vector2(70, 92), 19], [Vector2(472, 126), 19], [Vector2(503, 62), 8.5], [Vector2(486, 80), 8.5], [Vector2(520, 80), 8.5], [Vector2(503, 98), 8.5]],
	"cross": Rect2(90, 108, 44, 44),
	"soft": [Rect2(119, 58, 18, 11)],
	"keys": {"view": Rect2(119, 79, 18, 11), "left": Rect2(92, 63, 17, 17), "menu": Rect2(443, 79, 18, 11), "right": Rect2(443, 58, 18, 11)},
	"ways": {"view": [Vector2(114, 8), Vector2(114, 84), Vector2(119, 84)], "left": [Vector2(100, 18), Vector2(100, 63)], "right": [Vector2(452, 8), Vector2(452, 58)], "menu": [Vector2(469, 18), Vector2(469, 84), Vector2(461, 84)]},
	"cards": [["view", "left"], ["right", "menu"]],
}
## Any handheld: it does not show where the four are, so there are no lines.
const PLAIN := {
	"body": [[Rect2(20, 32, 540, 226), [78, 78, 104, 104]]],
	"screen": Rect2(136, 48, 308, 194),
	"round": [[Vector2(76, 88), 21], [Vector2(488, 152), 21], [Vector2(504, 66), 8.5], [Vector2(486, 84), 8.5], [Vector2(522, 84), 8.5], [Vector2(504, 102), 8.5]],
	"cross": Rect2(68, 130, 48, 48),
	"soft": [], "keys": {}, "ways": {},
	"cards": [["view", "menu"], ["left", "right"]],
}

## By InputPlumber's name. `models`: parts of what the computer itself says it
## is, for when that name is another one. `on_windows`: what the two are called
## on one that runs Windows.
const ALL := {
	"Lenovo Legion Go": {"name": "Legion Go", "models": ["83E1"], "called": LEGION, "shape": LEGION_GO},
	"Lenovo Legion Go 2": {"name": "Legion Go 2", "models": ["83N0", "83N1"], "called": LEGION, "shape": LEGION_GO_2},
	"Lenovo Legion Go S": {"name": "Legion Go S", "models": ["83L3", "83N6", "83Q2", "83Q3"], "called": SYSTEM, "on_windows": LEGION, "shape": LEGION_GO_S},
	"ASUS ROG Ally": {"name": "ROG Ally", "models": ["RC71L"], "called": ALLY, "shape": ROG_ALLY},
	"ASUS ROG Ally X": {"name": "ROG Ally X", "models": ["RC72LA"], "called": ALLY, "shape": ROG_ALLY},
	"ASUS ROG Xbox Ally": {"name": "ROG Xbox Ally", "models": ["RC73XA", "RC73YA"], "called": XBOX_ALLY, "shape": ROG_XBOX_ALLY},
}
## A longer name would push the rest off the title.
const LONGEST := 22


## `names`: what InputPlumber calls the controllers with these buttons. `model`:
## what the computer calls itself. The answer has `name`, `called` and `shape`.
static func of(names: Array, model: String, system := OS.get_name()) -> Dictionary:
	var id := _find(names, model)
	if id != "":
		var out: Dictionary = ALL[id]
		return out.merged({"called": out.on_windows}, true) if system == "Windows" and out.has("on_windows") else out
	var name_ := str(names[0]).strip_edges() if not names.is_empty() else ""
	return {"name": name_ if name_ != "" and name_.length() <= LONGEST else "handheld", "called": SOME, "shape": PLAIN}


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


## What the maker calls a back button, like "Y1". `capability`: InputPlumber's
## word for it, like "LeftPaddle1". "" for one nobody looked up.
static func back_name(device: Dictionary, capability: String) -> String:
	return device.get("back", {}).get(capability.trim_prefix("Gamepad:Button:"), "")
