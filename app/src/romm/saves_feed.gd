class_name SavesFeed
extends RefCounted
## Tells Activity what goes on with the saves on the player's RomM server.
## What works by itself is only written down there. What does not is said once.

var _activity: Activity
var _trouble: Trouble
var _saves: RommSaves
var _told := {}


func _init(activity: Activity, trouble: Trouble, saves: RommSaves, menus: SavesMenus) -> void:
	_activity = activity
	_trouble = trouble
	_saves = saves
	saves.going.connect(func(title: String, n: int, of: int, asked: bool) -> void:
		if of == 0:
			activity.drop("saves")
		else:
			activity.go("saves", "Keeping your saves", title, "%d of %d" % [n, of] if of > 1 else "", (n - 1.0) / of if of > 1 else -1.0, saves._stop, saves.look_at_all, asked))
	saves.went.connect(func(what: String, title: String, by: String) -> void:
		if what == "sent":
			activity.end("saves/sent", "good", "Save of %s sent" % title, "To your RomM server", Callable(), false)
		else:
			activity.end("saves/fetched", "good", "Save of %s fetched" % title, "From " + by, Callable(), false))
	saves.refused.connect(func(title: String, why: String) -> void:
		activity.end("saves/refused", "bad", "Save of %s stays here" % title if why != "large_state" else "Save state of %s stays here" % title, SavesMenus.WHY[why], Callable(), not _told.has(title + why))
		_told[title + why] = true)
	saves.ended.connect(_ended)
	menus.went_back = func(g: Game, how: String) -> void:
		if how == "ok":
			activity.end("saves/back", "good", "Your earlier save is back", g.plain_title())
		else:
			activity.end("saves/back", "bad", "The save stays as it was", {"busy": "The game still runs. End it first.", "inuse": "The game still runs. End it first.", "full": "There is no room for a copy of the one you have."}.get(how, "The earlier one is damaged."))


func _ended(how: String, count: Dictionary, asked: bool) -> void:
	if how in ["ok", "stopped"]:
		if how == "ok":
			_activity.forget("saves/waits")
			_told.erase("waits")
		if count.get("ask", 0) > 0:
			_activity.say("bad", "Two saves to choose from" if count.ask == 1 else "%d games have two saves" % count.ask)
		elif asked and how == "ok":
			_activity.end("saves/now", "good", "Your saves are up to date", _words(count))
		return
	if how == "playing":
		_activity.say("bad", "Not while a game runs")
		return
	_trouble.key("romm", how)
	var n := _saves.waiting()
	if how in ["refused", "rights"] or (n == 0 and not asked):
		return
	var p := Activity.past("wait", "Your saves could not be looked at" if n == 0 else "1 save waits for your server" if n == 1 else "%d saves wait for your server" % n, SavesMenus.NEEDS if how == "old" else RommWords.long(how))
	p.is_mild = true
	p.again = _saves.look_at_all if n == 0 else _saves.send_waiting.bind(true)
	_activity.add("saves/waits", p, asked or not _told.has("waits"))
	_told.waits = true


static func _words(count: Dictionary) -> String:
	var out := []
	if count.sent > 0:
		out.append("%d sent" % count.sent)
	if count.fetched > 0:
		out.append("%d fetched" % count.fetched)
	return ", ".join(out)
