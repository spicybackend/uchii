class_name SettingsTools
extends RefCounted
## What the groups of settings need from the rest of Uchii. main.gd fills it
## in; a test only what it is about.

## Opens a menu: title, rows, what to do with a pick, bright, note.
var menu := Callable()
## Opens any other layer, and closes the one on top.
var open := Callable()
var close := Callable()
## Plays one of Uchii's sounds.
var sound := func(_what: String) -> void: pass
## Draws everything again: colours, names of buttons or the clock changed.
var redraw := func() -> void: pass
## Shows the accent colour that is being tried on the home screen.
var try_accent := func() -> void: pass
## Other covers for the games of the stores.
var use_covers := func() -> void: pass
## Looks for games and tells what came of it. And whether that goes on now.
var look_for_games := func() -> void: pass
var is_looking := func() -> bool: return false
## `{ source: number of games }`, see GameLibrary.SOURCES, of those found here.
var sources := func() -> Dictionary: return {}
## One of them is shown or hidden now.
var sources_changed := func() -> void: pass
## Opens the accounts, at the service it is given.
var accounts := func(_service: String) -> void: pass
## Opens one of the long lists, see GameLists, and how many games of the stores
## are in theirs.
var lists := func(_kind: String) -> void: pass
var store_games := func() -> int: return 0
var activity := func() -> void: pass
## Something in the rows changed by itself.
var refresh := func() -> void: pass
## A few words about what is in Activity.
var activity_words := func() -> String: return ""


## Asks before something that cannot be taken back.
func ask(title: String, keep: String, does: String, note: String, then: Callable) -> void:
	menu.call(title, func() -> Array: return [["keep", "check-circle", keep, ""], ["do", "arrow-counter-clockwise", does, ""]], func(id: String) -> void:
		close.call()
		if id == "do":
			then.call()
	, false, note)


## The last row of a group: `keys` go back to how they were at first, after
## asking. `note` says what that means, and `then` puts it to use. `needed`:
## something differs that is not in the keys.
func reset_row(text: String, below: String, keys: Array, note: String, then: Callable, needed := false) -> SettingRow:
	needed = needed or SettingsReset.is_needed(keys)
	var go := func() -> void:
		SettingsReset.run(keys)
		then.call()
	var r := SettingRow.action("reset", "arrow-counter-clockwise", text, "", ask.bind(text + "?", "Keep them as they are", text, note, go), "Uchii asks once more before it does this.")
	if not needed:
		r.act = Callable()
		r.value = "Nothing to reset"
		r.says = "Everything is as it was at first."
	r.below = below
	r.apart = true
	return r
