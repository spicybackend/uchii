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
## All of them together, in bytes.
var size := 0
## For RommApi.picture, or "".
var cover_there := ""


## Whether Uchii would show it once it is here: another type of file would
## vanish after the download.
func fits() -> bool:
	return files.any(func(f: Array) -> bool: return RomSystems.takes(system, String(f[1]).get_extension().to_lower()) or String(f[1]).begins_with("PS3_GAME/"))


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
	for f: Array in r.files:
		g.size += f[2]
	return g
