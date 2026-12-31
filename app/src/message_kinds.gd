class_name MessageKinds
## Which kind of message each id in Activity is, and whether the status pill
## says it. This is only about words on the pill: everything still stands in
## Activity, and a problem still leaves its dot.
##
## A new id needs a place in here, or a test fails.

const ALL := "all"
const PROBLEMS := "problems"
const OFF := "off"
const CHOICES := [ALL, PROBLEMS, OFF]
const NAMES := ["All", "Only problems", "Off"]
## The small ring for what Uchii does by itself.
const RING := "messages/ring"
## `ids`: the part before the first "/".
const KINDS := {
	"messages/games": {"name": "New games", "icon": "game-controller", "ids": ["look", "new"], "says": "Games that Uchii found."},
	"messages/covers": {"name": "Covers and artwork", "icon": "image", "ids": ["covers", "store", "offline"], "says": "New pictures, or why there are none."},
	"messages/downloads": {"icon": "download-simple", "name": "Downloads and uploads", "ids": ["download", "removed", "romm", "upload"], "says": "Games that arrived from your RomM server, went there, or were removed."},
	"messages/saves": {"name": "Saves", "icon": "floppy-disk", "ids": ["saves", "closing"], "says": "Places that were saved, and saves on your server. If your place could not be saved, Uchii always says so."},
	"messages/emulators": {"name": "Emulators", "icon": "stack", "ids": ["install"], "says": "Emulators that are ready, or could not be installed."},
	"messages/achievements": {"name": "Achievements", "icon": "trophy", "ids": ["unlocked"], "says": "What you unlocked, after a game."},
	"messages/version": {"name": "New version", "icon": "tag", "ids": ["version"], "says": "When there is a newer Uchii."},
}
## What only the player can do something about: two saves to choose from, a key
## that is refused, a full device, a game that did not start. Always said.
const ALWAYS := ["ask", "key", "full", "start"]
const PROMISE := " What only you can solve always shows, and Activity keeps everything."


## The setting for messages with this id, or "" when there is none.
static func of(id: String) -> String:
	for key: String in KINDS:
		if id.get_slice("/", 0) in KINDS[key].ids:
			return key
	return ""


static func is_known(id: String) -> bool:
	return of(id) != "" or id.get_slice("/", 0) in ALWAYS


## Whether the pill says it. What has no kind is said: better a message too
## many than one that is missed.
static func wants(id: String, p: Activity.Past) -> bool:
	var key := of(id)
	if key == "" or p.is_yours or _loses_something(id, p):
		return true
	match Prefs.read(key):
		OFF: return false
		PROBLEMS: return p.how not in ["good", "stopped"]
	return true


## The player may think that their place in a game is safe when it is not.
static func _loses_something(id: String, p: Activity.Past) -> bool:
	return id == ClosingNews.ID and p.how == "bad" and not p.is_mild


static func rows() -> Array[SettingRow]:
	var out: Array[SettingRow] = []
	for key: String in KINDS:
		var kind: Dictionary = KINDS[key]
		out.append(SettingRow.choice(key, kind.icon, kind.name, NAMES, maxi(0, CHOICES.find(Prefs.read(key))), func(to: int) -> void: Prefs.write(key, CHOICES[to]), kind.says + PROMISE))
	return out
