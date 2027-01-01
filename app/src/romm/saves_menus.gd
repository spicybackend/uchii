class_name SavesMenus
extends RefCounted
## The rows and menus about saves on the player's RomM server: in the settings,
## in the menu of a game, and the question when there are two.

const NEEDS := "This needs RomM 5.5 or newer: older ones keep only one save, so another device could take its place. Update your server, then turn this on."
const ABOUT := "Sends the save after you play, and fetches a newer one before you start. For games in RetroArch and PCSX2 that are on your server too."
const STATES := "The game goes on right where it was, on another device too. They only fit the same core, or the same PCSX2, and take a few MB each. For PlayStation 2 it is the place where you closed the game, about 20 MB."
const NOW := "Do this before you leave home, and the newest saves are here without your server too."
## Why the save of a game stays here.
const WHY := {
	"system": "Saves of this system stay on this device: its games share one memory, or keep their saves in a way Uchii does not know well enough.",
	"emulator": "Only saves of games in RetroArch and PCSX2 can go to your server.",
	"own": "Its emulator uses your own settings, so Uchii does not know where its saves are.",
	"server": "Your server does not have this game, so its save stays on this device.",
	"name": "Another game here has the same name, and both use one save. So it stays on this device.",
	"discs": "Each disc has a save of its own here. Put a list of the discs beside them (.m3u) to keep it on your server.",
	"second_disc": "Its save goes to your server with the first disc of the game.",
	"disc": "Uchii does not know yet which disc this is. Start the game once, then its save can go to your server.",
	"twice": "Another game here is the same disc, and both use one save on the memory card. So it stays on this device.",
	"two_cards": "It has a save on both memory cards, and Uchii cannot tell which one counts. So they stay on this device.",
	"odd_card": "Uchii does not know this kind of memory card well enough, so it leaves the card alone.",
	"own_card": "You gave this game memory card settings of its own in PCSX2. So its save stays on this device.",
	"card_full": "The save from your server does not fit on the memory card. Delete something on the card, then start the game again.",
	"other_card": "What your server has for it is not a save of this disc, so the one here was left alone.",
	"card_away": "Another program holds the PlayStation 2 memory card, and the game would start without it. Nothing is lost. Close PCSX2 if it is open, then try again. If that does not help, restart this device.",
	"held": "Another program holds the save of this game, so Uchii could not put it in its place yet. Nothing is lost. Try again in a moment. If that does not help, restart this device.",
	"unread": "Its save could not be read just now, as another program may be using it. Nothing was changed, and Uchii tries again later.",
	"left": "You chose to keep the save of this game on this device only.",
	"card": "Its memory card has saves of other games too, so it stays on this device.",
	"large": "Its save is larger than your server takes, so it stays on this device.",
	"large_state": "Its save state is larger than your server takes, so that stays here. The save of the game itself was sent.",
	"other_form": "The place where you closed it last is from a newer or much older PCSX2 than the one here, which cannot go on there. It stays on your server. Update PCSX2 on both devices.",
	"damaged": "What your server has for it does not arrive whole, so the save here was left alone.",
	"denied": "Your server did not take its save. Uchii tries again later.",
	"full": "There is no room for a copy of the save here, so it was left alone. Make some room on this device.",
	"other_core": "This one is only a place in the game, from another core or emulator. Choose that one for the game again, then go back to it.",
	"hardcore": "Your server has a save from RetroAchievements hardcore mode for it. Uchii does not put another one in its place.",
}

## Why there are two saves, see SaveTrip._ask_about.
const TWO := {
	"": "You played on both.",
	"card": "PCSX2 uses another memory card than before, with another save of this game.",
	"form": "You played on both. The place on your server is from another version of PCSX2, so only its save can be used here.",
}

var _saves: RommSaves
## Opens a menu: title, rows, what to do with a pick, bright, note.
var _menu: Callable
## Closes the one on top, and shows it again when something in it changed.
var _close: Callable
var _again: Callable
## Opens the account of the server.
var connect_again := Callable()
## Opens the list of all saves.
var open_list := Callable()
## How turning it on went.
var _how := ""


func _init(saves: RommSaves, menu: Callable, close: Callable, again: Callable) -> void:
	_saves = saves
	_menu = menu
	_close = close
	_again = again


# ---- in the settings


## None without a server.
func rows() -> Array[SettingRow]:
	if not Accounts.has("romm"):
		return []
	var is_on := _saves.is_on()
	var keep := SettingRow.toggle("saves", "floppy-disk", "Keep saves on RomM", is_on, _flip, ABOUT)
	if not is_on and _how != "":
		keep.value = "Checking" if _how == "checking" else RommWords.short(_how) if _how != "old" else "Needs RomM 5.5"
		keep.says = NEEDS if _how == "old" else RommWords.long(_how) if _how != "checking" else ABOUT
	var out: Array[SettingRow] = [SettingRow.head("Saves on your RomM server"), keep]
	if not is_on:
		return out
	if _saves.state == "old":
		keep.value = "Needs RomM 5.5"
		keep.says = NEEDS
		return out
	if not _saves.has_right():
		var r := SettingRow.page("saves_right", "cloud", "Connect your server again", "", connect_again, RommWords.SAVES_AGAIN)
		r.needs = 1
		r.mark = "!"
		out.append(r)
		return out
	out.append(SettingRow.toggle("states", "stack", "Save states too", Prefs.read(RommSaves.STATES), func() -> void:
		Prefs.flip(RommSaves.STATES)
		_saves.changed.emit()
	, STATES))
	var n := _saves.waiting()
	var now := SettingRow.action("saves_now", "arrows-clockwise", "Send and fetch now", last(), _saves.look_at_all.bind(true), NOW)
	if n > 0:
		now.value = "1 waits" if n == 1 else "%d wait" % n
	if _saves.state != "":
		now.says = RommWords.long(_saves.state)
	out.append(now)
	out.append(SettingRow.page("saves_list", "list", "Your saves", "", open_list, "What each game saved, here and on your server, and whether both are the same."))
	return out


## For every game at once, from the list of saves.
func all() -> void:
	_menu.call("All saves", func() -> Array: return [["now", "arrows-clockwise", "Look at all saves now", last(), {"below": "Sends and fetches what is newer"}]], func(_id: String) -> void:
		_close.call()
		_saves.look_at_all()
	, false, "This is for every game, not only those in the list. " + NOW)


## Shows the menu on top again.
func refresh() -> void:
	_again.call()


func last() -> String:
	return "Last: " + Activity.when(_saves.notes.last, int(Time.get_unix_time_from_system()), int(Time.get_time_zone_from_system().bias) * 60) if _saves.notes.last > 0 else ""


func _flip() -> void:
	if _saves.is_on():
		_how = ""
		_saves.turn_off()
	else:
		turn_on()


## `after` is called once it is known whether the server can do it.
func turn_on(after := Callable()) -> void:
	_how = "checking"
	_saves.changed.emit()
	_saves.turn_on(func(how: String) -> void:
		_how = how if how not in ["ok", "again"] else ""
		_saves.changed.emit()
		if after.is_valid():
			after.call()
		if how == "again":
			connect_again.call())


func needs() -> Array[Activity.Need]:
	var out: Array[Activity.Need] = []
	if not _saves.is_on():
		return out
	if not _saves.has_right() and not Accounts.is_refused("romm"):
		out.append(Needs._need("saves/right", "bad", "Connect your RomM server again", "Its key may not keep saves yet", "Connect", connect_again))
	for one: Array in _saves.choices():
		var g: Game = one[1]
		out.append(Needs._need("saves/" + one[0], "question", "Which save of %s?" % g.plain_title(), "PCSX2 uses another memory card than before" if one[2].get("why") == "card" else "You played on this device and on %s" % one[2].get("by", "another device") if one[2].get("by") != "this device" else "The one here and the one on your server are different", "Choose", ask.bind(g, _saves.choose)))
	return out


# ---- two saves


## `then` gets the game's id in SaveNotes and "here", "there" or "later".
## `starts`: the game starts after that.
func ask(g: Game, then: Callable, starts := false) -> void:
	var id := SaveNotes.id_of(g)
	var about: Dictionary = _saves.notes.of(id).ask
	if about.is_empty():
		then.call(id, "later")
		return
	_menu.call("Which save of %s?" % g.plain_title(), func() -> Array: return choices(about, starts), func(pick: String) -> void:
		_close.call()
		then.call(id, pick)
	, false, two(about) + " The save you do not choose is kept too: here under Earlier saves, and on your server.")


## The game did not start, as its save could not get its place. `then` gets
## whether it starts without that now. Not called when the player leaves it.
func ask_held(g: Game, then: Callable) -> void:
	_menu.call("%s did not start" % g.plain_title(), func() -> Array: return [
		["again", "arrows-clockwise", "Try again", ""],
		["without", "play", "Start without the save", "", {"below": "Uchii keeps the card with your saves" if g.system == "ps2" else "Uchii keeps the save for later"}],
		["later", "clock", "Not now", ""],
	], func(pick: String) -> void:
		_close.call()
		if pick != "later":
			then.call(pick == "without")
	, false, WHY["card_away" if g.system == "ps2" else "held"])


static func two(about: Dictionary) -> String:
	return TWO.get(about.get("why", ""), TWO[""])


static func choices(about: Dictionary, starts := false) -> Array:
	var now := int(Time.get_unix_time_from_system())
	var by: String = about.get("by", "another device")
	var here := RommApi.whole(about.get("here"))
	var ago := RommApi.whole(about.get("ago"))
	return [
		["here", "game-controller", "This device", InGame.ago(here, now) if here > 0 else ""],
		["there", "cloud", (by.left(1).to_upper() + by.substr(1) if by != "this device" else "The one") + " on RomM", InGame.ago(0, ago + maxi(0, now - RommApi.whole(about.get("asked")))) if ago >= 0 else ""],
		["later", "clock", "Decide later", "Play the one here" if starts else ""],
	]


# ---- in the menu of a game


## Its row there, or empty when there is nothing to say.
func row(g: Game) -> Array:
	if g.store != "rom" or not SaveUnit.ENDS.has(g.system) or not (_saves.is_on() or not _saves.earlier(g).is_empty()):
		return []
	var value := ""
	if _saves.is_on():
		value = "Choose one" if not _saves.notes.of(SaveNotes.id_of(g)).ask.is_empty() else "On RomM" if _saves.why_not(g) == "" and _saves.notes.of(SaveNotes.id_of(g)).id > 0 and _saves.notes.of(SaveNotes.id_of(g)).why == "" else ""
	return ["saves", "floppy-disk", "Saves", value]


func of(g: Game) -> void:
	_menu.call("Saves of " + g.plain_title(), func() -> Array: return _rows_of(g), _picked.bind(g), false, func() -> String: return note(g))


func _rows_of(g: Game) -> Array:
	var out := []
	var why := _saves.why_not(g) if _saves.is_on() else "off"
	if why == "" and not _saves.notes.of(SaveNotes.id_of(g)).ask.is_empty():
		out.append(["choose", "question", "Choose between two saves", ""])
	if why in ["", "left"]:
		out.append(["keep", "cloud", "Keep on RomM", "On" if why == "" else "Off"])
	var n := _saves.earlier(g).size()
	out.append(["earlier", "clock-counter-clockwise", "Earlier saves", str(n) if n > 0 else "None yet"])
	return out


func note(g: Game) -> String:
	if not _saves.is_on():
		return "Earlier saves are copies from before another save took their place."
	var why := _saves.why_not(g)
	if why != "":
		return WHY[why]
	var n := _saves.notes.of(SaveNotes.id_of(g))
	if WHY.has(n.why):
		return WHY[n.why]
	if n.waits:
		return "It goes to your server when that can be reached."
	return "Your server has it." if n.id > 0 else "It goes to your server after you play."


## What a row of `of` does, for another menu that has it too.
func pick(id: String, g: Game) -> void:
	_picked(id, g)


func _picked(id: String, g: Game) -> void:
	match id:
		"choose":
			_close.call()
			ask(g, _saves.choose)
		"keep": _saves.leave_out(g, _saves.why_not(g) == "")
		"earlier":
			if not _saves.earlier(g).is_empty():
				earlier(g)


func earlier(g: Game) -> void:
	_menu.call("Earlier saves", func() -> Array:
		return _saves.earlier(g).map(func(e: Dictionary) -> Array: return [str(e.n), "floppy-disk", "From this device" if e.from in ["", "this device"] else "From " + e.from, _when(e.at)])
	, func(pick: String) -> void:
		for e: Dictionary in _saves.earlier(g):
			if str(e.n) == pick:
				_ask_back(g, e)
	, false, "Copies from before another save took their place. Uchii keeps the last %d." % SaveShelf.MOST)


func _ask_back(g: Game, e: Dictionary) -> void:
	_menu.call("Go back to this save?", func() -> Array: return [["keep", "check-circle", "Keep the one I have", ""], ["back", "clock-counter-clockwise", "Go back to it", _when(e.at)]], func(pick: String) -> void:
		_close.call()
		if pick == "back":
			_saves.bring_back(g, e, func(how: String) -> void:
				went_back.call(g, how)
				_again.call())
	, false, "The save you have now is kept as an earlier one too.")


## Tells how that went.
var went_back := func(_g: Game, _how_: String) -> void: pass


static func _when(at: int) -> String:
	return InGame.ago(at, int(Time.get_unix_time_from_system())) if at > 0 else ""
