class_name SetupDesk
extends RefCounted
## What the pages of the setup need from the rest of Uchii, and what they
## remember between each other. main.gd fills it in.

## How long an answer about the controllers counts, in milliseconds.
const PAD_LASTS := 1000

var tools: SettingsTools
var buttons: ButtonMap
var roms: RomLibrary
var menus: RomMenus
var romm: RommLibrary
var installer: FlatpakInstall
var queue: InstallQueue
var art: Art

## The store games that are not hidden, and all that has a tile.
var store_games := func() -> Array[Game]: return [] as Array[Game]
var tiles := func() -> Array[Game]: return [] as Array[Game]
## Uchii still looks for games.
var is_looking := func() -> bool: return false
## Makes an AccountsDesk whose news the rest of Uchii hears.
var accounts := Callable()
## Another number of rows on the home screen.
var use_rows := func(_to: int) -> void: pass
## A small home screen as it would be now, `[grid, banner, status]` to put
## somewhere, or nothing.
var home := func() -> Array: return []
## The controls follow what was chosen.
var use_controls := func() -> void: pass

## Maker and product of the controller that was used last, see PadList.
var _pad_id := ""
var _pad := {}
var _pad_at := -PAD_LASTS
## Emulators that are missing and that the player does not want.
var unticked := {}
## Those that were given to the queue from here. What came of each is up to
## `install_state` and `installed`.
var asked := {}
## Folders with ROMs that were seen, and whether each is used. One that is
## turned off stays in sight, to be turned on again.
var folders := {}
## Emulators that started with the player's own settings when they were first
## seen. They stay in sight when that changes.
var used: Array[String] = []


## The connected controller that counts, `{ id, name }`: the one used last, or
## the first. An `id` of "" is one nobody can tell, and empty is none at all.
func pad() -> Dictionary:
	if Time.get_ticks_msec() - _pad_at >= PAD_LASTS:
		_pad_at = Time.get_ticks_msec()
		_pad = {"id": "", "name": "controller"} if HelloPart.has_pad() else {}
		for one: Dictionary in PadList.all(buttons.is_here()):
			if one.is_here and (_pad.get("id", "") == "" or one.id == _pad_id):
				_pad = {"id": one.id, "name": one.name}
	return _pad


func use_pad(id: String) -> void:
	if id != _pad_id:
		_pad_id = id
		_pad_at = -PAD_LASTS


## All the player has with the stores that show.
func count() -> int:
	return store_games.call().size() + roms.roms.size()


## Nothing was found anywhere, and nothing more will come by itself.
func is_empty() -> bool:
	if is_looking.call() or not roms.roms.is_empty() or not roms.unclear.is_empty() or folders.values().has(false):
		return false
	return tools.sources.call().values().all(func(n: int) -> bool: return n == 0)


## Brings `folders` up to date. What the last look found is enough: asking the
## drives again would stop the picture on a slow card.
func learn_folders() -> void:
	for path: String in roms.seen[0] if not roms.seen.is_empty() else []:
		if not folders.has(path):
			folders[path] = true
	for path: Variant in Prefs.read("roms/left_out"):
		if path is String and not folders.has(path):
			folders[path] = false


func use_folder(path: String, on: bool) -> void:
	folders[path] = on
	if on:
		RomPlaces.add("roms", path)
	else:
		RomPlaces.remove("roms", path)
	roms.note_place("roms", path, on)
	roms.look()


## `[games, systems]` in one folder.
func in_folder(path: String) -> Array:
	var n := 0
	var systems := {}
	for g in roms.roms:
		if g.path.begins_with(path.trim_suffix("/") + "/"):
			n += 1
			systems[g.system] = true
	return [n, systems.size()]


func learn_used() -> void:
	for id in EmulatorNeeds.used_before(roms):
		if id not in used:
			used.append(id)


# ---- installing


## "" when nothing happens with it, "now", "waits", "here" or "failed".
func install_state(id: String) -> String:
	if installer.id != "" and installer.id == Emulators.package(id):
		return "now"
	if queue.failed.has(id):
		return "failed"
	if installer.here.has(Emulators.package(id)):
		return "here"
	return "waits" if id in queue.waiting() else ""


## How many of those that were asked for are here now.
func installed() -> int:
	return asked.keys().filter(func(id: String) -> bool: return install_state(id) == "here").size()


func can_install(one: Dictionary) -> bool:
	return one.package != "" and FlatpakInstall.is_possible()


## The ids that the button installs.
func to_install() -> Array[String]:
	var out: Array[String] = []
	for one in EmulatorNeeds.missing(roms):
		if can_install(one) and not unticked.has(one.id) and install_state(one.id) in ["", "failed"]:
			out.append(one.id)
	return out


func install() -> void:
	var all := to_install()
	for id in all:
		asked[id] = true
	if not all.is_empty():
		queue.add(all)
