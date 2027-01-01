class_name RommGame
extends Game
## A game on the player's RomM server that is not on this device. Its store is
## "romm", so nothing that starts, pins or covers a ROM here takes it for one.

## Its number on the server. It can change when the game is added there again.
var number := 0
## The file's name, or that of the folder around a game of several files.
var name_there := ""
var in_folder := false
## `[number, path, bytes, md5]` each. The path starts below the game's folder.
## Its names were checked: none is hidden or leads out of there. RomM's MD5 of
## a zip is that of what is inside.
var files: Array = []
## The number of a PlayStation 2 disc, or "".
var disc := ""
## All of them together, in bytes.
var size := 0
## For RommApi.picture, or "".
var cover_there := ""

## Its files never change, so one look is enough: 1, 0, or -1 before it.
var _fits := -1


## Whether Uchii would show it once it is here: another type of file, or one
## that is only a part of other games, would vanish after the download.
func fits() -> bool:
	if _fits < 0:
		_fits = int(_look_if_it_fits())
	return _fits == 1


func _look_if_it_fits() -> bool:
	return files.any(func(f: Array) -> bool:
		var ext := String(f[1]).get_extension().to_lower()
		var stem := String(f[1]).get_file().get_basename()
		if String(f[1]).begins_with("PS3_GAME/"):
			return true
		if not RomSystems.takes(system, ext) or RomNames.is_extra(stem):
			return false
		return not RomSystems.is_arcade(system) or ext == "neo" or RomNames.arcade(stem) != "")


func file() -> String:
	return name_there


## Whether `g`, a game on this device, is this one after the download.
func is_same_as(g: Game) -> bool:
	return g.system == system and (g.path.get_file() == name_there or (in_folder and g.path.contains("/" + name_there + "/")))


## The other way round of `from`.
func record() -> Dictionary:
	var out := {"id": number, "title": title, "system": system, "name": name_there, "folder": in_folder, "files": files, "cover": cover_there}
	if disc != "":
		out.disc = disc
	return out


static func from(r: Dictionary) -> RommGame:
	var g := RommGame.new()
	g.store = "romm"
	g.number = r.id
	g.id = str(g.number)
	g.system = r.system
	g.title = r.title
	g.name_there = r.name
	g.in_folder = r.folder
	g.files = r.files
	g.cover_there = r.cover
	g.disc = r.get("disc", "")
	for f: Array in r.files:
		g.size += f[2]
	return g
