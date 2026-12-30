class_name Retro
extends Node
## Points and progress from RetroAchievements, with the player's own key.
## The unlocking itself happens in the emulator.

signal changed
## How it took the key, each time it was asked: "ok", "refused" or "offline".
signal answered(how: String)

const KEPT := "user://retro.json"
const EVERY := 30 * 60
## Without internet it asks again after this long.
const SOON := 4 * 60
const PICTURES := "https://media.retroachievements.org"

var web: Web
## `{ user, points, rank, games: [{ title, system, icon, done, total }],
## recent: { title, game, points, badge } }`, or empty.
var facts := {}

var _asked := 0


static func _base() -> String:
	var custom := OS.get_environment("UCHII_RETRO")
	return custom if custom != "" else "https://retroachievements.org/API"


func _ready() -> void:
	if Accounts.has("retro") and FileAccess.file_exists(KEPT):
		var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(KEPT))
		facts = j if j is Dictionary else {}


## Asks again when the last answer is old.
func refresh() -> void:
	if Accounts.has("retro") and Time.get_unix_time_from_system() - _asked > EVERY:
		check(func(_how: String) -> void: pass)


## `done` gets "ok", "refused" or "offline".
func check(done: Callable) -> void:
	_asked = int(Time.get_unix_time_from_system())
	var url := "%s/API_GetUserSummary.php?u=%s&y=%s&g=4&a=5" % [_base(), Accounts.read("retro", "user").uri_encode(), Accounts.read("retro", "key").uri_encode()]
	web.ask(url, PackedStringArray(["User-Agent: Uchii"]), func(code: int, json: Variant) -> void:
		if code == 200 and json is Dictionary and json.has("TotalPoints"):
			facts = read(json)
			SafeFile.write_text(KEPT, JSON.stringify(facts))
			answered.emit("ok")
			changed.emit()
			Web.tell(done, "ok")
			return
		var how := outcome(code, json)
		if how == "offline":
			_asked -= EVERY - SOON
		answered.emit(how)
		changed.emit()
		Web.tell(done, how))


## For an answer without points. One that is no JSON is not from the service,
## but from something in between, such as the page of a hotel.
static func outcome(code: int, json: Variant) -> String:
	return "refused" if code == 401 or (code in [200, 403, 404, 422] and json != null) else "offline"


## Why there is nothing to show: "none" without a key, "refused", or "waiting".
static func missing() -> String:
	return "none" if not Accounts.has("retro") else "refused" if Accounts.is_refused("retro") else "waiting"


func forget() -> void:
	facts = {}
	_asked = 0
	DirAccess.remove_absolute(KEPT)
	changed.emit()


static func read(json: Dictionary) -> Dictionary:
	var out := {"user": str(json.get("User", "")), "points": _int(json.get("TotalPoints")), "rank": _int(json.get("Rank")), "games": [], "recent": {}}
	var awarded: Variant = json.get("Awarded")
	for g: Variant in json.get("RecentlyPlayed", []) if json.get("RecentlyPlayed") is Array else []:
		if not g is Dictionary:
			continue
		var a: Variant = awarded.get(str(_int(g.get("GameID")))) if awarded is Dictionary else null
		out.games.append({
			"title": str(g.get("Title", "")), "system": str(g.get("ConsoleName", "")), "icon": str(g.get("ImageIcon", "")),
			"done": _int(a.get("NumAchieved")) if a is Dictionary else 0,
			"total": _int(a.get("NumPossibleAchievements")) if a is Dictionary else _int(g.get("AchievementsTotal")),
		})
	var newest := ""
	var recent: Variant = json.get("RecentAchievements")
	for group: Variant in recent.values() if recent is Dictionary else []:
		for one: Variant in group.values() if group is Dictionary else []:
			if one is Dictionary and str(one.get("DateAwarded", "")) > newest:
				newest = str(one.DateAwarded)
				out.recent = {"title": str(one.get("Title", "")), "game": str(one.get("GameTitle", "")), "points": _int(one.get("Points")), "badge": str(one.get("BadgeName", ""))}
	return out


static func _int(v: Variant) -> int:
	return int(v) if v is float or v is int or (v is String and v.is_valid_int()) else 0
