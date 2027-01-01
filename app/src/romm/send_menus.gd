class_name SendMenus
extends RefCounted
## The rows and menus about sending games to the player's RomM server: in the
## settings, in the menu of a game, and for many games at once.

const ABOUT := "Puts games from this device on your server, one by one from their menu, or many from the list of your games. Nothing here or there is replaced or removed."
const NEEDS := "This needs RomM 5.5 or newer. Update your server, then turn this on."
const AGAIN := "To add games, connect your server once more: its key may only read them so far. Scan the code and approve Uchii again."
const NOT_ALLOWED := "Your account on that server may only look at games. Whoever runs it can make you an Editor in RomM. Then connect it again."

var _send: RommSend
var _romm: RommLibrary
var _saves: RommSaves
## Opens a menu: title, rows, what to do with a pick, bright, note.
var _menu: Callable
## Closes the one on top, and shows it again when something in it changed.
var _close: Callable
var _again: Callable
## Opens the account of the server.
var connect_again := Callable()
## Opens the list of the games the server does not have, and the ROMs here.
var open_list := Callable()
var own := func() -> Array[Game]: return []

## What the menu that is open is about: `[game, files]` each, and how many of
## those that were chosen cannot go, and why the first cannot.
var _some := []
var _left := 0
var _why := ""
var _is_looking := false
var _turn := 0


func _init(send: RommSend, romm: RommLibrary, saves: RommSaves, menu: Callable, close: Callable, again: Callable) -> void:
	_send = send
	_romm = romm
	_saves = saves
	_menu = menu
	_close = close
	_again = again
	send.arrived.connect(func(_j: SendJob, _was_there: bool) -> void: _again.call())
	send.landed.connect(func(_j: SendJob) -> void: _again.call())
	send.failed.connect(func(_j: SendJob, _reason: String) -> void: _again.call())
	send.stopped.connect(func(_j: SendJob) -> void: _again.call())


# ---- in the settings


func rows() -> Array[SettingRow]:
	if not Accounts.has("romm"):
		return []
	var out: Array[SettingRow] = [SettingRow.head("Adding games to your RomM server"), SettingRow.toggle("send", "upload-simple", "Send games to RomM", _send.is_on(), _flip, ABOUT)]
	if not _send.is_on():
		return out
	if _send.has_right():
		out.append(SettingRow.page("to_send", "list", "Games to send", GameSettings.count(_count()) if is_possible() else "", open_list, "Those your server does not have. Open one to send it, or send all of them at once."))
		return out
	var r := SettingRow.page("send_right", "cloud", "Connect your server again", "", connect_again, NOT_ALLOWED if _send.is_not_allowed() else AGAIN)
	# Nothing the player can do alone needs no mark.
	r.needs = 0 if _send.is_not_allowed() else 1
	r.mark = "!" if r.needs > 0 else ""
	out.append(r)
	return out


func _flip() -> void:
	var on := not _send.is_on()
	Prefs.write(RommSend.SEND, on)
	_send.switched()
	if on and not _send.has_right():
		connect_again.call()


func needs() -> Array[Activity.Need]:
	var out: Array[Activity.Need] = []
	if _send.is_empty() or Accounts.is_refused("romm"):
		return out
	var n := _send.games().size()
	var title := "1 game waits to be sent" if n == 1 else "%d games wait to be sent" % n
	if _send.is_on() and not _send.has_right():
		out.append(Needs._need("upload", "bad", title, NOT_ALLOWED if _send.is_not_allowed() else AGAIN, "Connect", connect_again))
	elif _send.is_on() and _send.is_stuck() and _send.why_stuck() != "start":
		out.append(Needs._need("upload", "bad", title, NEEDS if _send.why_stuck() == "old" else RommWords.long(_send.why_stuck()), "Try again", _send.resume))
	return out


# ---- in the menu of a game


## Its row there, or empty: without a server, or when the game is there.
func row(g: Game) -> Array:
	if g.store != "rom" or not is_possible() or g.system in RommSystems.HIDDEN:
		return []
	var j := _send.find(g)
	if j:
		return ["send", "upload-simple", "Sending to RomM", _far(j)]
	return ["send", "upload-simple", "Send to RomM", ""] if can_go(g) else []


## There is a server, and it is known what it has.
func is_possible() -> bool:
	return Accounts.has("romm") and _romm.is_settled() and not _romm.is_first()


## `{ key: true }` of the games here that are there too.
func all_there() -> Dictionary:
	var out := {}
	for key: String in _romm.all_here().values():
		out[key] = true
	return out


## Not there, and not on its way.
func can_go(g: Game, there := all_there()) -> bool:
	return g.system not in RommSystems.HIDDEN and not there.has(g.key()) and not _send.has(g)


func _count() -> int:
	var there := all_there()
	return (own.call() as Array[Game]).filter(func(g: Game) -> bool: return can_go(g, there)).size()


func _far(j: SendJob) -> String:
	if _send.is_stuck():
		return "Waits"
	if j.is_landed:
		return "RomM looks for it"
	return "On its way" if j == _send.current() else "In the queue"


func of(g: Game) -> void:
	if _send.has(g):
		_menu.call(g.plain_title(), func() -> Array:
			var out := [["keep", "check-circle", "All right", ""]]
			if _send.is_stuck():
				out = [["again", "arrows-clockwise", "Try again", ""]]
			return out + [["stop", "x", "Stop sending it", ""]] if _send.has(g) else out
		, _on_its_way_picked.bind(g), false, func() -> String: return _on_its_way(g))
		return
	ask([g] as Array[Game])


func _on_its_way(g: Game) -> String:
	var j := _send.find(g)
	if j == null:
		return "It is on your server now." if not can_go(g) else ""
	if _send.is_stuck():
		return "It waits for your server."
	if j.is_landed:
		return "All of it was sent. " + ("RomM shows it after its next scan." if j.is_told else "RomM is looking for it.")
	return ("It is on its way." if j == _send.current() else "It waits for its turn.") + " While you play, it waits."


func _on_its_way_picked(id: String, g: Game) -> void:
	_close.call()
	match id:
		"again": _send.resume()
		"stop":
			if _send.has(g):
				_send.stop_all([_send.find(g)] as Array[SendJob])


# ---- the question before


## Asks before these are sent. First it looks at their files.
func ask(games: Array[Game]) -> void:
	_turn += 1
	_some = []
	_left = 0
	_why = ""
	_is_looking = true
	var turn := _turn
	_menu.call("Send %s to RomM?" % (games[0].plain_title() if games.size() == 1 else GameShelf.count(games.size())), _ask_rows, _asked, false, _question)
	var list := games.map(func(g: Game) -> Array: return [g, g.system, g.path])
	var found: Array = await SaveTrip.on_worker(func() -> Array: return list.map(func(one: Array) -> Array: return SendPack.look(one[1], one[2])))
	if turn != _turn:
		return
	_is_looking = false
	for i in games.size():
		if found[i][0] == "":
			_some.append([games[i], found[i][1]])
		else:
			_left += 1
			_why = SendPack.WHY[found[i][0]] if _why == "" else _why
	_again.call()


func _ask_rows() -> Array:
	var no := [["close", "check-circle", "Not now", ""]]
	if _is_looking:
		return no
	if _some.is_empty():
		return [["close", "check-circle", "All right", ""]]
	if not _send.is_on() or not _send.has_right():
		return no + [["connect", "cloud", "Connect your server again", ""]]
	var out := no + [["send", "upload-simple", "Send it" if _some.size() == 1 else "Send them", RommWords.size(_bytes())]]
	if not _saves.is_on() and _with_saves() > 0:
		out.append(["saves", "floppy-disk", "Send saves too", "Off"])
	return out


func _bytes() -> int:
	return _some.reduce(func(sum: int, one: Array) -> int: return sum + SendPack.bytes_of(one[1]), 0)


## How many of them have a save that can be kept there.
func _with_saves() -> int:
	return _some.filter(func(one: Array) -> bool: return _saves.why_not_there(one[0]) == "").size()


func _question() -> String:
	if _is_looking:
		return "Looking at the files."
	if _some.is_empty():
		return _why if _left == 1 else "None of these can be sent. " + _why
	if not _send.is_on() or not _send.has_right():
		return NOT_ALLOWED if _send.is_on() and _send.is_not_allowed() else AGAIN
	var out := []
	if _some.size() == 1:
		var like := _romm.named_like(_some[0][0])
		if not like.is_empty():
			out.append("Your server has a game with this name already, as %s." % like[0])
	if _left > 0:
		out.append("%s cannot be sent: they are folders of files, or a part is missing." % GameShelf.count(_left) if _left > 1 else "1 game cannot be sent. " + _why)
	out.append(_about_saves())
	out.append("Your own %s here." % ("file stays" if _some.size() == 1 else "files stay"))
	return " ".join(out)


func _about_saves() -> String:
	var n := _with_saves()
	if n == 0:
		return "Its save stays on this device: %s" % SavesMenus.WHY[_saves.why_not_there(_some[0][0])] if _some.size() == 1 else "Their saves stay on this device."
	if not _saves.is_on():
		return "Its save stays here, as Keep saves on RomM is off." if _some.size() == 1 else "Their saves stay here, as Keep saves on RomM is off."
	if _some.size() == 1:
		return "Its save goes along, if it has one."
	return "Their saves go along." if n == _some.size() else "Saves go along for %d of them." % n


## Turns on keeping saves there.
var turn_on_saves := Callable()


func _asked(id: String) -> void:
	if id == "saves":
		turn_on_saves.call()
		return
	_close.call()
	match id:
		"connect":
			Prefs.write(RommSend.SEND, true)
			_send.switched()
			connect_again.call()
		"send":
			var games: Array[Game] = []
			var there := all_there()
			games.assign(_some.map(func(one: Array) -> Game: return one[0]).filter(func(g: Game) -> bool: return can_go(g, there)))
			var packs := {}
			for one: Array in _some:
				packs[one[0].key()] = one[1]
			_send.add_all(games, packs)
			# The menu of the game is still open below.
			_again.call()
