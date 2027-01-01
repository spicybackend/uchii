class_name RomResume
## Starts a RetroArch game at the state saved last, when the player wants that.
## That can also be the one from when the game closed, see KeptStart.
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
	if not wants(choice, game):
		return -1
	# A newer one, saved in RetroArch's own menu, is not known well enough.
	var slot := InGame.first_slot(choice, game)
	return slot if counts(choice, game) == slot else -1


## The slot of the state that was noted last, if it still belongs to what the
## game itself has saved, or -1. Also when the player does not start with it.
static func counts(choice: String, game: Game) -> int:
	var note_: Variant = _notes().get(game.key())
	var slot := int(StoreFiles.text(note_, "slot")) if note_ is Dictionary and StoreFiles.text(note_, "slot").is_valid_int() else -1
	return slot if slot >= 0 and _now(choice, game, slot) == note_ else -1


## The game did not start with its state, so that one is not tried again.
static func forget(game: Game) -> void:
	var all: Variant = SafeFile.json_or_null(NOTES)
	if all != null and all.erase(game.key()):
		SafeFile.write_text(NOTES, JSON.stringify(all))


## The game that starts again at once, to go on where it was. That was asked for
## then and there, so it counts for more than the setting.
static var once := ""
## The one that starts again from the beginning, for the same reason.
static var anew := ""


static func is_on(game: Game) -> bool:
	return anew != game.key() and (Prefs.read(PREF) or once == game.key())


## Both count for one start only.
static func settle() -> void:
	once = ""
	anew = ""


## The player wants it, and the game's own save can be compared.
static func wants(choice: String, game: Game) -> bool:
	return is_on(game) and choice.begins_with("ra:") and Emulators.uses_ours("retroarch") and game.system not in LEFT_OUT


## A state was saved in `slot`, right after the game's own save was written.
## `saved` is what that was. It is not read again here: if the game saves once
## more meanwhile, the newer save would count as part of the older state.
static func note(choice: String, game: Game, slot: int, saved := save_of(game)) -> void:
	var all: Variant = SafeFile.json_or_null(NOTES)
	if all == null:
		# Without what was in there, those of all other games would go.
		SafeFile.could_not(NOTES)
		return
	all[game.key()] = _now(choice, game, slot).merged({"save": saved}, true)
	SafeFile.write_text(NOTES, JSON.stringify(all))


## As text, so that it is the same after it was in a file. The core is part of
## it: a state of one says nothing to another.
static func _now(choice: String, game: Game, slot: int) -> Dictionary:
	return {"with": choice, "slot": str(slot), "at": str(InGame.saved_at("retroarch", game, slot)), "save": save_of(game)}


## What the game itself has saved, in one word.
static func save_of(game: Game) -> String:
	var out := PackedStringArray()
	for f in GameSaves.by_name(game):
		# A clock goes on by itself.
		if f.get_extension() != "rtc":
			out.append(f.get_extension() + " " + SafeFile.sum(f))
	out.sort()
	return ", ".join(out)


## Where RetroArch keeps what games save themselves.
static func folder(game: Game) -> String:
	return ProjectSettings.globalize_path("user://saves/%s/saves" % game.system)


static func _notes() -> Dictionary:
	return SafeFile.json(NOTES)
