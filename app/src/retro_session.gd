class_name RetroSession
extends Node
## After an emulated game: asks RetroAchievements once what was unlocked while
## it ran, and tells it as one message. The emulator did the unlocking and has
## shown it over the game already.
##
## No clock of this device is used, as it can be wrong: the service is asked for
## the last so many minutes, and counts them by its own clock.

## The unlocks that were told, so that the next game does not tell them again.
const TOLD := "user://retro_told.json"
const KEPT := 200
## Seconds until it is asked: the last one may still be on its way there.
const WAIT := 4.0
## Added to how long the game ran, in seconds.
const SLACK := 30
const LONGEST := 24 * 60
## So many are named.
const NAMED := 4

var web: Web
var _activity: Activity
var _retro: Retro


func _init(activity: Activity, retro: Retro) -> void:
	_activity = activity
	_retro = retro


## Seconds that only ever go forward. On Linux those of sleep count too, which
## Godot's own leave out.
static func uptime() -> float:
	var f := FileAccess.open("/proc/uptime", FileAccess.READ) if OS.get_name() == "Linux" else null
	var got := f.get_line().get_slice(" ", 0).to_float() if f else 0.0
	return got if got > 0.0 else Time.get_ticks_msec() / 1000.0


## A game that ran for so many seconds has ended.
func ended(seconds: float) -> void:
	if not Accounts.has("retro") or Accounts.is_refused("retro"):
		return
	var from := uptime() - seconds
	get_tree().create_timer(WAIT).timeout.connect(_ask.bind(from))


static func minutes(seconds: float) -> int:
	return clampi(ceili((seconds + SLACK) / 60.0), 1, LONGEST)


func _ask(from: float) -> void:
	if not Accounts.has("retro"):
		return
	var url := "%s/API_GetUserRecentAchievements.php?u=%s&y=%s&m=%d" % [Retro._base(), Accounts.read("retro", "user").uri_encode(), Accounts.read("retro", "key").uri_encode(), minutes(uptime() - from)]
	web.ask(url, PackedStringArray(["User-Agent: Uchii"]), _answered)


func _answered(code: int, json: Variant) -> void:
	if code != 200 or not json is Array:
		# Without internet nothing is said: the emulator could not unlock
		# anything either. As in RetroGames, a question that the service does
		# not like says nothing about the key.
		if code == 401 or (code == 403 and json != null):
			_retro.answered.emit("refused")
		return
	var told := _told()
	var new := read(json, told)
	if new.is_empty() or not Accounts.has("retro"):
		return
	told.append_array(new.map(func(a: Dictionary) -> String: return a.key))
	SafeFile.write_text(TOLD, JSON.stringify(told.slice(-KEPT)))
	_activity.add("unlocked/" + new[-1].key, about(new))
	# The points on the home screen are old now.
	_retro.check(func(_how: String) -> void: pass)


static func _told() -> Array:
	var d: Variant = StoreFiles.parse(StoreFiles.whole(TOLD))
	return d if d is Array else []


static func forget() -> void:
	if FileAccess.file_exists(TOLD):
		DirAccess.remove_absolute(TOLD)


## `{ key, title, game }` of each that was not told, the oldest first.
static func read(json: Array, told: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var seen := []
	for a: Variant in json:
		if not a is Dictionary or not a.get("Title") is String:
			continue
		var id := Retro._int(a.get("AchievementID"))
		# The date makes it another one when it is unlocked again in hardcore mode.
		var key := "%d/%s" % [id, a.get("Date", "")]
		if id > 0 and id not in seen and key not in told:
			seen.append(id)
			out.append({"key": key, "title": a.Title, "game": str(a.get("GameTitle", "")), "at": str(a.get("Date", ""))})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at < b.at)
	return out


static func about(new: Array[Dictionary]) -> Activity.Past:
	var games := []
	for a in new:
		if a.game not in games:
			games.append(a.game)
	var lines := []
	for game: String in games:
		var names := new.filter(func(a: Dictionary) -> bool: return a.game == game).map(func(a: Dictionary) -> String: return a.title)
		var list := ", ".join(names.slice(0, NAMED)) + (" and %d more" % (names.size() - NAMED) if names.size() > NAMED else "")
		lines.append((game + ": " if game != "" else "") + list + ("" if list.right(1) in [".", "!", "?"] else "."))
	return Activity.past("good", "1 achievement unlocked" if new.size() == 1 else "%d achievements unlocked" % new.size(), " ".join(lines))
