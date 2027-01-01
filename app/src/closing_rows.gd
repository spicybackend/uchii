class_name ClosingRows
extends RefCounted
## The two ways to close a game that runs, for Uchii's own menus: with the
## player's place saved, or without. Only where the emulator can save it; the
## others have one row that closes. What can lose something is asked once more.

const SAVE := "save_game"
const DROP := "drop_game"

var _player: RomPlayer
## The row that asks now, or "".
var _sure := ""


func _init(player: RomPlayer) -> void:
	_player = player


## Empty where there is only one way.
func rows(title: String) -> Array:
	var can := _player.promise()
	if can == "no":
		_sure = ""
		return []
	return [
		[SAVE, "floppy-disk", maybe() if _sure == SAVE else "Save and close", "", {"below": title}],
		[DROP, "x-circle", lost() if _sure == DROP else "Close without saving", "", {"below": title}],
	]


static func lost() -> String:
	return "Sure? Unsaved progress is lost"


## Where the player has to know what ends: on Windows it can be something else than
## a game, and anywhere another one than the game in front.
static func closes(what: String) -> String:
	return "Sure? This closes " + what


## It was never tried with this game.
static func maybe() -> String:
	return "Sure? It saves first, if it can"


static func asks(what: String, promise: String) -> bool:
	return what != SAVE or promise != "yes"


## Closes the game, or asks. True when it closes.
func pick(id: String) -> bool:
	if id not in [SAVE, DROP]:
		_sure = ""
		return false
	if not _player.is_running():
		# It has ended meanwhile.
		return true
	if asks(id, _player.promise()) and _sure != id:
		_sure = id
		return false
	_sure = ""
	_player.quit_game(KeptState.SAVE if id == SAVE else KeptState.DROP)
	return true


## The player went to another row. True when the question is gone with that.
func leave() -> bool:
	var was := _sure
	_sure = ""
	return was != ""
