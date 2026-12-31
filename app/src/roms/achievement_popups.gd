class_name AchievementPopups
## What emulators show over a game about achievements: they draw it, Uchii only
## sets it, and only where they run with Uchii's settings. Until the player has
## chosen something the emulator's own value stays.
##
## Each name was looked up in the source of the released version, see NOTES.md.

const AS_IT_IS := "as_it_is"
const SHOW := "show"
const HIDE := "hide"
const CHOICES := [AS_IT_IS, SHOW, HIDE]
const UNLOCKED := "achievements/unlocked"
const PROGRESS := "achievements/progress"
const BOARDS := "achievements/leaderboards"
const SOUND := "achievements/sound"
const FILES := {
	"retroarch": "/config/retroarch/retroarch.cfg", "pcsx2": "/data/PCSX2/inis/PCSX2.ini",
	"ppsspp": "/memstick/PSP/SYSTEM/ppsspp.ini", "dolphin": "/user/Config/RetroAchievements.ini",
}
## What was there before ours, for when the player takes a choice back.
const NOTE := "/achievements.json"
## `{ emulator: { part: { key: its value when nobody chose } } }`. A number is
## a place on the screen, and NOWHERE hides it. Dolphin has nothing for an
## unlocked achievement alone.
const NOWHERE := -1
const KEYS := {
	"retroarch": {
		UNLOCKED: {"cheevos_visibility_unlock": true, "cheevos_visibility_mastery": true},
		PROGRESS: {"cheevos_challenge_indicators": true, "cheevos_visibility_progress_tracker": true},
		BOARDS: {"cheevos_visibility_lboard_start": true, "cheevos_visibility_lboard_submit": true, "cheevos_visibility_lboard_cancel": true, "cheevos_visibility_lboard_trackers": true},
		SOUND: {"cheevos_unlock_sound_enable": false},
	},
	"pcsx2": {
		UNLOCKED: {"Notifications": true}, PROGRESS: {"Overlays": true},
		BOARDS: {"LeaderboardNotifications": true, "LBOverlays": true}, SOUND: {"SoundEffects": true},
	},
	"ppsspp": {
		UNLOCKED: {"AchievementsUnlockedPos": 4}, PROGRESS: {"AchievementsChallengePos": 3, "AchievementsProgressPos": 3},
		BOARDS: {"AchievementsLeaderboardTrackerPos": 3, "AchievementsLeaderboardStartedOrFailedPos": 3, "AchievementsLeaderboardSubmittedPos": 3},
		SOUND: {"AchievementsSoundEffects": true},
	},
	"dolphin": {
		PROGRESS: {"ChallengeIndicatorsEnabled": true, "ProgressEnabled": false}, BOARDS: {"LeaderboardTrackerEnabled": true}, SOUND: {"SoundFeedback": true},
	},
}


static func chosen(part: String) -> String:
	var v: String = Prefs.read(part)
	return v if v in CHOICES else AS_IT_IS


static func section(id: String) -> String:
	return "" if id == "retroarch" else "Achievements"


## Once the emulator's settings file is there, at each start. `dir` is
## user://emulators/<id>.
static func set_up(id: String, dir: String) -> void:
	if KEYS.has(id):
		FastSpeed.keep(dir + NOTE, dir + FILES[id], settings(id, dir))


## `{ section: { key: value } }` of what the player chose.
static func settings(id: String, dir: String) -> Dictionary:
	var out := {}
	for part: String in KEYS[id]:
		var choice := chosen(part)
		for key: String in KEYS[id][part] if choice != AS_IT_IS else {}:
			var usual: Variant = KEYS[id][part][key]
			# One that shows already keeps its place on the screen.
			if usual is int and choice == SHOW and is_on(_own(id, dir, key), usual):
				continue
			out.get_or_add(section(id), {})[key] = _written(id, usual, choice == SHOW)
	return out


static func _written(id: String, usual: Variant, on: bool) -> String:
	if usual is int:
		return str(usual if on else NOWHERE)
	match id:
		"retroarch": return "\"%s\"" % on
		"pcsx2": return str(on)
	return str(on).capitalize()


## The value without Uchii's choice, or null when the emulator has its usual one.
static func _own(id: String, dir: String, key: String) -> Variant:
	var here: Variant = EmulatorFiles.read(dir + FILES[id], section(id), key)
	var was: Variant = StoreFiles.json(dir + NOTE).get(section(id), {}).get(key)
	return was[0] if was is Array and FastSpeed._same(here, was[1]) else here


static func is_on(value: Variant, usual: Variant) -> bool:
	var text := str(value).trim_prefix("\"").trim_suffix("\"").to_lower() if value != null else ""
	if usual is int:
		return (int(text) if text.is_valid_int() else usual) != NOWHERE
	return usual if text == "" else text in ["true", "1"]


## What the emulator does by itself: "on", "off", "partly", or "" when it has
## no setting for that. Reads files: for a worker.
static func now(id: String, dir: String, part: String) -> String:
	if not KEYS[id].has(part):
		return ""
	var all: Array = KEYS[id][part].keys().map(func(key: String) -> bool: return is_on(_own(id, dir, key), KEYS[id][part][key]))
	return "partly" if true in all and false in all else "on" if true in all else "off"
