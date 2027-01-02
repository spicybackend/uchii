class_name KeptStart
## Goes back to the state a game was left with, see KeptState: at its start, or
## by hand while it runs. RetroArch only loads what is in its own folder, so it
## gets a link there, under a name it reads but never writes.

## Slots nobody uses. It only loads from a slot by number.
const SPARE := [999, 998, 997, 996, 995]


## The state to start `game` with, or "". Only one that belongs to what the
## game itself saved last, and not when a slot has a newer one.
static func to_start(choice: String, game: Game) -> String:
	if choice == Pcsx2State.ID:
		return Pcsx2State.to_start(game)
	return newest(choice, game) if RomResume.wants(choice, game) else ""


## The same, also when the player does not start with it.
static func newest(choice: String, game: Game) -> String:
	if not choice.begins_with("ra:") or not KeptState.is_possible(choice):
		return ""
	var noted := KeptState.of(KeptState.notes(), game)
	var newest_slot := InGame.saved_at("retroarch", game, InGame.first_slot(choice, game))
	for pair: Array in [["again", KeptState.again(game)], ["now", KeptState.file(game)], ["before", KeptState.older(game)]]:
		var n: Variant = noted.get(pair[0])
		# If the newest slot was there already, nobody has saved in one since,
		# whatever its time says.
		if n is Dictionary and _fits(choice, game, n, pair[1]) and (int(n.at) >= newest_slot or n.get("slot_at") == str(newest_slot)):
			return pair[1]
	return ""


static func _fits(choice: String, game: Game, note: Dictionary, path: String) -> bool:
	if note.get("with") != choice or not FileAccess.file_exists(path) or str(FileAccess.get_modified_time(path)) != note.get("at"):
		return false
	# Some cores keep saves in folders below, which the mark says nothing
	# about. There it has to be from the very last time.
	if note.has("later") and not DirAccess.get_directories_at(RomResume.folder(game)).is_empty():
		return false
	return note.get("save") == RomResume.save_of(game) and StateFile.is_whole(path)


## The slot to start `game` with, or -1, after what is needed for it is there.
static func slot(choice: String, game: Game) -> int:
	if not choice.begins_with("ra:"):
		return -1
	var first := InGame.first_slot(choice, game)
	var closed := to_start(choice, game)
	if closed != "" and lead(game, first, closed):
		return first
	var at := RomResume.slot_for(choice, game)
	# One from last time that could not go would be loaded instead of the slot.
	return -1 if at >= 0 and is_lead(InGame.state_file("retroarch", game, 0) + "%d.entry" % at) else at


## RetroArch looks for "stateN.entry" before the slot N it is told to start
## with. So the slot itself stays as it is.
static func lead(game: Game, slot: int, to: String) -> bool:
	return _link(InGame.state_file("retroarch", game, 0) + "%d.entry" % slot, to)


static func _link(at: String, to: String) -> bool:
	if WindowsEmulators.is_here():
		# Players may make no links to files there, so it is a copy, and a note
		# says that it is ours.
		return not FileAccess.file_exists(at) and SafeFile.write_text(_note_of(at), "") and DirAccess.copy_absolute(to, at) == OK
	var d := DirAccess.open(at.get_base_dir())
	return d != null and not d.file_exists(at) and not d.is_link(at) and d.create_link(to, at) == OK


## A link of ours, in the folder with the slots.
static func is_lead(path: String) -> bool:
	if WindowsEmulators.is_here():
		return path.ends_with(".entry") and FileAccess.file_exists(_note_of(path))
	var d := DirAccess.open(path.get_base_dir())
	return d != null and d.is_link(path) and d.read_link(path).contains("/closed/")


static func _note_of(at: String) -> String:
	return at.get_base_dir().get_base_dir() + "/closed/" + at.get_file() + ".ours"


static func clear(game: Game) -> void:
	var first := InGame.state_file("retroarch", game, 0)
	for f in DirAccess.get_files_at(first.get_base_dir()) if DirAccess.dir_exists_absolute(first.get_base_dir()) else PackedStringArray():
		var path := first.get_base_dir() + "/" + f
		if f.begins_with(first.get_file()) and is_lead(path):
			# While it is still there, the note has to say that it is ours.
			if DirAccess.remove_absolute(path) == OK and WindowsEmulators.is_here():
				DirAccess.remove_absolute(_note_of(path))


## Goes back to it in the game that runs. For a worker.
static func load_in(door: String, game: Game) -> void:
	for n: int in SPARE:
		var at := InGame.state_file("retroarch", game, n)
		if _link(at, KeptState.file(game)):
			InGame.tell(door, "%s %d" % [InGame.ALL.retroarch.load, n])
			# It opens the file with one of its next pictures.
			OS.delay_msec(2000)
			DirAccess.remove_absolute(at)
			return
