class_name StateBefore
## Keeps the state that a new one replaces, one step back, in case it was saved
## by accident. It is beside the slots, in `replaced`, and not one of them.
##
## The others look after themselves: Dolphin keeps it as lastState.sav, PCSX2
## as .backup. And before loading, all but PCSX2 remember where the player was.


## `state`: the file that will be replaced, or "" where that is not known.
static func file(state: String) -> String:
	return state.get_base_dir().get_base_dir() + "/replaced/" + state.get_file()


## For a worker. The old copies go only once the new one is there.
static func keep(state: String) -> void:
	if state == "" or not FileAccess.file_exists(state):
		return
	var to := file(state)
	DirAccess.make_dir_recursive_absolute(to.get_base_dir())
	var part := to + ".part"
	if DirAccess.copy_absolute(state, part) != OK or _size(part) != _size(state):
		DirAccess.remove_absolute(part)
		print("the state before this one could not be kept")
		return
	DirAccess.rename_absolute(part, to)
	_drop_others(to)


## The same for one that was already out of the way, at `from`. It stays there
## when it cannot be moved.
static func take(from: String, state: String) -> void:
	if _size(from) <= 0:
		DirAccess.remove_absolute(from)
		return
	var to := file(state)
	DirAccess.make_dir_recursive_absolute(to.get_base_dir())
	if DirAccess.rename_absolute(from, to) == OK:
		_drop_others(to)


static func _size(path: String) -> int:
	var f := FileAccess.open(path, FileAccess.READ)
	return f.get_length() if f else -1


## The copies of this game's other slots: one step back is enough, and states
## can be large.
static func _drop_others(kept: String) -> void:
	var game := kept.get_file().get_basename() + "."
	for f in DirAccess.get_files_at(kept.get_base_dir()):
		if f.begins_with(game) and not f.trim_prefix(game).contains(".") and f != kept.get_file():
			DirAccess.remove_absolute(kept.get_base_dir() + "/" + f)
