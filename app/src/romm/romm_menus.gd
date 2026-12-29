class_name RommMenus
extends RefCounted
## The menu of a game that is only on the player's RomM server.

var _romm: RommLibrary
## Opens a menu: title, rows, what to do with a pick, bright, note.
var _menu: Callable
## Closes the one on top.
var _close: Callable
## Shows the menu on top again, as something in it has changed.
var _again: Callable
## How the server answered when the menu opened, see RommApi.
var _how := ""
## Goes up with each menu, so that a late answer is not about another game.
var _turn := 0


func _init(romm: RommLibrary, menu: Callable, close: Callable, again: Callable) -> void:
	_romm = romm
	_menu = menu
	_close = close
	_again = again


func game(g: RommGame) -> void:
	_how = _romm.state if _romm.state == "refused" else ""
	_turn += 1
	_menu.call(g.plain_title(), func() -> Array: return rows(g), func(_id: String) -> void: _close.call(), false, func() -> String: return note(g))
	if _how == "" and g.fits():
		_romm.api.hello(Accounts.read("romm", "address"), _answered.bind(_turn))


func _answered(how: String, _version: Variant, turn: int) -> void:
	if turn == _turn and how != "ok" and how != _how:
		_how = how
		_again.call()


func rows(_g: RommGame) -> Array:
	return [["close", "check-circle", "All right", ""]]


func note(g: RommGame) -> String:
	var about := "%s, %s. " % [g.store_name(), RommWords.size(g.size)]
	if not g.fits():
		return about + RommWords.NOT_FOR_US
	if _how != "":
		return about + RommWords.long(_how)
	return about + RommWords.AWAY
