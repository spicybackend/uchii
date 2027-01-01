class_name SavesFeed
extends RefCounted
## Tells Activity what goes on with the saves on the player's RomM server.
## The pill says when a save went to the server or came from it, and after each
## game whose save has to wait.

const LONGEST := 42
const IN_USE := "The memory card is in use. Close PCSX2 if it is open, then try again."

## What was said to be not up to date gets there without the player.
var _is_passing := false
var _activity: Activity
var _trouble: Trouble
var _saves: RommSaves
var _told := {}
## `[what, title, by]` of the round that is on. It is told as one thing at the
## end, as a round can be about many games.
var _went := []
var _is_round := false


func _init(activity: Activity, trouble: Trouble, saves: RommSaves, menus: SavesMenus) -> void:
	_activity = activity
	_trouble = trouble
	_saves = saves
	saves.going.connect(func(title: String, n: int, of: int, asked: bool) -> void:
		_is_round = of > 0
		if of == 0:
			activity.drop("saves")
		else:
			activity.go("saves", "Keeping your saves", title, "%d of %d" % [n, of] if of > 1 else "", (n - 1.0) / of if of > 1 else -1.0, saves._stop, saves.look_at_all, asked))
	saves.went.connect(func(what: String, title: String, by: String) -> void:
		_went.append([what, title, by])
		# Before a game the starting screen says it, and after the game it
		# would be old news.
		if not _is_round:
			_tell_went(false))
	saves.refused.connect(func(title: String, why: String) -> void:
		activity.end("saves/refused", "bad", {"large_state": "Save state of %s stays here", "other_form": "%s cannot go on at its last place"}.get(why, "Save of %s stays here") % title if why != Ps2Saves.AWAY else "Your memory card is not in its place", SavesMenus.WHY[why], Callable(), why == Ps2Saves.AWAY or not _told.has(title + why))
		_told[title + why] = true)
	saves.ended.connect(_ended)
	menus.went_back = func(g: Game, how: String) -> void:
		if how == "ok":
			activity.end("saves/back", "good", "Your earlier save is back", g.plain_title())
		else:
			activity.end("saves/back", "bad", "The save stays as it was", {"busy": "The game still runs. End it first.", "inuse": "The game still runs. End it first.", "full": "There is no room for a copy of the one you have."}.get(how, SavesMenus.WHY.get(how, "The earlier one is damaged.")))


## The pill has one line, and "sent" comes after the title.
static func _short(title: String) -> String:
	return title if title.length() <= LONGEST else title.left(LONGEST - 1).strip_edges() + "…"


## `tell`: the pill says it too.
func _tell_went(tell: bool) -> void:
	for what: String in ["sent", "fetched"]:
		var some := _went.filter(func(w: Array) -> bool: return w[0] == what)
		if some.is_empty():
			continue
		var is_one := some.size() == 1
		var p := Activity.past("good", "Save of %s %s" % [_short(some[0][1]), what] if is_one else "%d saves %s" % [some.size(), what])
		p.detail = "To your RomM server" if what == "sent" else "From " + some[0][2] if is_one and some[0][2] != "" else "From your RomM server"
		_activity.add("saves/%s/%s" % [what, some[0][1] if is_one else ""], p, tell)
	_went.clear()


func _ended(how: String, count: Dictionary, asked: bool) -> void:
	# To someone who asked, the end says how many.
	_tell_went(not (asked and how == "ok"))
	if how in ["ok", "stopped"]:
		if how == "ok":
			_activity.forget("saves/waits")
			_told.erase("waits")
		var left: Array = count.get("left", [])
		if asked and how == "ok":
			_is_passing = not left.is_empty() and left.all(func(one: Array) -> bool: return one[1] not in RommSaves.LASTS)
		elif how == "ok" and _is_passing and _saves.waiting() == 0:
			_is_passing = false
			# What is newer there only comes when the player asks, or plays.
			if count.get("newer", 0) == 0:
				_activity.forget("saves/now")
		if count.get("ask", 0) > 0:
			_activity.say("ask/saves", "bad", "Two saves to choose from" if count.ask == 1 else "%d games have two saves" % count.ask)
		if asked and how == "ok" and not left.is_empty():
			_activity.end("saves/now", "bad", "Save of %s is not up to date" % _short(left[0][0].plain_title()) if left.size() == 1 else "%d saves are not up to date" % left.size(), _why(left), _saves.look_at_all)
		elif asked and how == "ok" and count.get("ask", 0) == 0:
			_activity.end("saves/now", "good", "Your saves are up to date", _words(count))
		elif asked and how == "ok":
			_activity.forget("saves/now")
		return
	if how == "playing":
		_activity.say("saves", "bad", "Not while a game runs")
		return
	_trouble.key("romm", how)
	var n := _saves.waiting()
	if how in ["refused", "rights"] or (n == 0 and not asked):
		return
	var p := Activity.past("wait", "Your saves could not be looked at" if n == 0 else "1 save waits for your server" if n == 1 else "%d saves wait for your server" % n, SavesMenus.NEEDS if how == "old" else RommWords.long(how))
	p.more = RommWords.short(how)
	p.is_mild = true
	p.again = _saves.look_at_all if n == 0 else _saves.send_waiting.bind(true)
	_activity.add("saves/waits", p, asked or _saves.just_played or not _told.has("waits"))
	_told.waits = true


## What the player can do about those in `left`. If there are several reasons, it
## is the first, with its games: there is no room for more.
static func _why(left: Array) -> String:
	var by := {}
	for one: Array in left:
		var is_held: bool = one[1] in ["inuse", "stopped"]
		var why: String = IN_USE if is_held and one[0].system == "ps2" else SavesMenus.WHY.get("held" if is_held else one[1], "Try again in a moment.")
		by.get_or_add(why, []).append(one[0].plain_title())
	var first: String = by.keys()[0]
	if by.size() == 1:
		return first
	return "%s%s: %s" % [by[first][0], " and %d more" % (by[first].size() - 1) if by[first].size() > 1 else "", first]


static func _words(count: Dictionary) -> String:
	var out := []
	if count.sent > 0:
		out.append("%d sent" % count.sent)
	if count.fetched > 0:
		out.append("%d fetched" % count.fetched)
	var n: int = count.get(SaveTrip.ONLY_THERE, 0)
	if n > 0:
		out.append("%d that you deleted here %s on your server" % [n, "stays" if n == 1 else "stay"])
	return ", ".join(out)
