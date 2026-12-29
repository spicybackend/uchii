class_name RomResume
## Starts a RetroArch game at the state saved last, when the player wants that.
##
## A state brings the game's own save along as it was then, and RetroArch
## writes that over the newer one. So each state is noted together with what the
## game's save was, and only counts while that is still the same.

const PREF := "roms/resume"
const NOTES := "user://resume.json"
## Their games share a save file, or keep it where we do not look.
const LEFT_OUT := ["dreamcast", "segacd", "saturn"]


## The slot to start `game` with, or -1 to start it as usual.
static func slot_for(choice: String, game: Game) -> int:
	if not Prefs.read(PREF) or not choice.begins_with("ra:") or not Emulators.uses_ours("retroarch") or game.system in LEFT_OUT:
		return -1
	var note: Variant = _notes().get(game.key())
	if not note is Dictionary:
		return -1
	# A newer one, saved in RetroArch's own menu, is not known well enough.
	var slot := InGame.first_slot(choice, game)
	return slot if _now(choice, game, slot) == note else -1


## A state was saved in `slot`, right after the game's own save was written.
static func note(choice: String, game: Game, slot: int) -> void:
	var all := _notes()
	all[game.key()] = _now(choice, game, slot)
	var f := FileAccess.open(NOTES, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(all))


## As text, so that it is the same after it was in a file. The core is part of
## it: a state of one says nothing to another.
static func _now(choice: String, game: Game, slot: int) -> Dictionary:
	return {"with": choice, "slot": str(slot), "at": str(InGame.saved_at("retroarch", game, slot)), "save": _save(game)}


## What the game itself has saved, in one word.
static func _save(game: Game) -> String:
	var name_ := game.path.get_file().get_basename() + "."
	var dir := "user://saves/%s/saves" % game.system
	var out := PackedStringArray()
	for f in DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray():
		# A clock goes on by itself.
		if f.begins_with(name_) and f.get_extension() != "rtc":
			out.append(f.get_extension() + " " + FileAccess.get_md5(dir + "/" + f))
	out.sort()
	return ", ".join(out)


static func _notes() -> Dictionary:
	var d: Variant = StoreFiles.parse(StoreFiles.whole(NOTES))
	return d if d is Dictionary else {}
