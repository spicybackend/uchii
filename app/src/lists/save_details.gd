class_name SaveDetails
extends RefCounted
## The menu of one game in the list of saves: what is here, what is on the
## server, and why. What can be done from it are the actions of SavesMenus, with
## their questions. The other rows only say something.

var _shelf: SavedShelf
var _menus: SavesMenus
## Opens a menu: title, rows, what to do with a pick, bright, note.
var _menu: Callable
## Opens the menu of a game that is only on the server.
var _open_game: Callable
var _game: Game


func _init(shelf: SavedShelf, menus: SavesMenus, menu: Callable, open_game: Callable) -> void:
	_shelf = shelf
	_menus = menus
	_menu = menu
	_open_game = open_game
	shelf.seen_anew.connect(func(g: Game) -> void:
		if _game and g.key() == _game.key():
			_menus.refresh.call_deferred())
	shelf.ask.ended.connect(func() -> void:
		if _game and shelf.ask.problem != "":
			_menus.refresh.call_deferred())


func open(g: Game) -> void:
	_game = g
	_menu.call("Saves of " + g.plain_title(), func() -> Array: return rows(g), _picked.bind(g), false, func() -> String: return note(g))
	_shelf.look_at(g)


func rows(g: Game) -> Array:
	var e := _shelf.entry(g)
	if e == null:
		return [["none", "check-circle", "Nothing is saved for this game", ""]]
	var out := []
	if e.how == SaveStanding.ASK and not e.note.ask.is_empty():
		out.append(["choose", "question", "Choose between two saves", "", {"opens": true}])
	if not g is RommGame:
		out.append(["here", "game-controller", "On this device", _here_words(g, e)] + ([{"below": "On the memory card in slot %d" % e.here.card}] if e.here.card > 0 else []))
	if e.here.closed_at > 0:
		out.append(["closed", "play", "Where you closed it", _both(e.here.closed_at, e.here.closed_size)])
	if not e.here.slots.is_empty():
		out.append(_slots_row(e.here))
	if _shelf.with_server():
		out.append(_there_row(e))
		if not g is RommGame and e.why in ["", "left"]:
			out.append(["keep", "cloud", "Keep on RomM", "On" if e.why == "" else "Off"])
	if e.here.earlier > 0:
		out.append(["earlier", "clock-counter-clockwise", "Earlier saves", str(e.here.earlier), {"opens": true}])
	if g is RommGame:
		out.append(["game", "download-simple", "The game itself", "Not here", {"opens": true}])
	return out


func _here_words(g: Game, e: SavedShelf.Entry) -> String:
	if e.here.size > 0:
		return _both(e.here.at, e.here.size)
	return "No save" if SavesHere.can_tell(g.system) and _is_ours(g) and e.here.why == "" else "Not known"


## Uchii knows where the emulator of `g` keeps what it saves.
func _is_ours(g: Game) -> bool:
	var id := Emulators.program_of(_shelf.choice(g))
	return id == "" or Emulators.uses_ours(id)


static func _both(at: int, size: int) -> String:
	return "%s, %s" % [InGame.ago(at, int(Time.get_unix_time_from_system())), RommWords.size(size)]


static func _slots_row(o: SavesHere.One) -> Array:
	var numbers := o.slots.map(func(s: Array) -> String: return str(s[0]))
	var newest := o.newest_slot()
	if numbers.size() == 1:
		return ["slots", "stack", "Save state in slot " + numbers[0], InGame.ago(newest[1], int(Time.get_unix_time_from_system()))]
	var last: String = numbers.pop_back()
	return ["slots", "stack", "Save states", "Slots %s and %s" % [", ".join(numbers), last], {"below": "The newest is in slot %d, %s" % [newest[0], SavedShelf.ago(newest[1])]}]


func _there_row(e: SavedShelf.Entry) -> Array:
	var r := ["there", "cloud", "On your server", ""]
	if e.snap:
		var made := SaveStanding.made(e.snap, e.answer)
		var parts := []
		if made > 0:
			parts.append(InGame.ago(made, int(Time.get_unix_time_from_system())))
		if e.snap.save_id > 0:
			parts.append(RommWords.size(e.snap.save_size))
		r[3] = ", ".join(parts)
		var from := "From " + SaveStanding.by(e.snap)
		if not e.snap.states.is_empty():
			from += ", with a save state" if e.snap.save_id > 0 else ", only a save state"
		r.append({"below": from})
	elif e.file == 0:
		r[3] = "Game is not there" if e.why == "server" else "Not known"
	elif _shelf.ask.is_open(e.file):
		r[3] = "Asking"
	elif e.answer == null:
		r[3] = RommWords.short(_shelf.ask.problem) if _shelf.ask.problem != "" else "Not asked yet"
	elif e.answer.how == "ok":
		r[3] = "No save" if e.is_marked else "Comparing"
	else:
		r[3] = "Game is gone" if e.answer.how == "gone" else RommWords.short("broken")
	return r


func note(g: Game) -> String:
	var e := _shelf.entry(g)
	if e == null:
		return ""
	var out := []
	if _shelf.with_server():
		out.append(e.words)
		out.append(_shelf.why(e))
		if e.answer and _shelf.ask.problem != "":
			out.append("Your server last answered " + SavedShelf.ago(e.answer.at))
	elif not g is RommGame and not _is_ours(g):
		out.append("%s uses your own settings, so Uchii does not know where its saves are." % Emulators.name_of(Emulators.program_of(_shelf.choice(g))))
	if not g is RommGame and not SavesHere.can_tell(g.system) and e.why != "system":
		out.append(_shelf.together(g.system))
	if e.here.why == Ps2Saves.NO_DISC and not _shelf.with_server():
		out.append("Start the game once, then Uchii knows which save on the memory card is its own.")
	if e.here.is_shared and e.why != "name":
		out.append("Another game here has the same name, and both use one save.")
	return GameFacts.sentences(out)


func _picked(id: String, g: Game) -> void:
	match id:
		"choose", "keep": _menus.pick(id, g)
		"earlier": _menus.earlier(g)
		"game": _open_game.call(g)
