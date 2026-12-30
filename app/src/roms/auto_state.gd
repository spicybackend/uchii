class_name AutoState
## RetroArch's own saving when it ends: it writes a state "auto" after the last
## picture, right before the game's own save, however it is ended. It only loads
## one when Uchii asks for it, see KeptState.
##
## RetroArch keeps every setting it was started with. So what the player had
## before is noted, and comes back when Uchii does not want this any more.

const USUAL := {"savestate_auto_save": "false", "savestate_auto_load": "false"}
const OURS := {"savestate_auto_save": "true", "savestate_auto_load": "false"}


## What to set at this start. `config`: RetroArch's settings, `dir`: Uchii's
## folder for it.
static func change(config: String, dir: String, on: bool) -> Dictionary:
	var note := _note(dir)
	if on:
		_remember(config, note)
		return OURS
	if not FileAccess.file_exists(note):
		return {}
	var before := USUAL.duplicate()
	before.merge(EmulatorFiles.values(note, USUAL.keys()), true)
	if _now(config) != before:
		return before
	# RetroArch has taken them back.
	DirAccess.remove_absolute(note)
	return {}


## A player whose RetroArch already went on where it ended wants that from
## Uchii too. Asked before the first start that saves.
static func went_on_by_itself(config: String, dir: String) -> bool:
	return not FileAccess.file_exists(_note(dir)) and _now(config).savestate_auto_load == "true"


static func _note(dir: String) -> String:
	return dir + "/before_closing.cfg"


static func _now(config: String) -> Dictionary:
	var out := USUAL.duplicate()
	out.merge(EmulatorFiles.values(config, USUAL.keys()), true)
	return out


static func _remember(config: String, note: String) -> void:
	if not FileAccess.file_exists(note):
		EmulatorFiles.ini(note, {}, {"": _now(config)})
