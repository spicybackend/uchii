class_name GameSaves
## The files in which a game itself keeps its progress, as far as Uchii can
## tell. Only with Uchii's settings, as the places of others are not known.

## States and what Uchii makes are no saves of the game.
const NOT_IN := ["states", "closed", "replaced", "cache", "shader", "tmp"]
## Dolphin, Cemu and Azahar have a whole console in there.
const MOST := 5000


## `since`: when the game started, in Unix time. RetroArch names its saves after
## the game. For the others it is what changed while it ran.
static func of(choice: String, game: Game, since: int) -> PackedStringArray:
	var id := Emulators.program_of(choice)
	if not Emulators.ALL.has(id) or not Emulators.uses_ours(id):
		return PackedStringArray()
	return by_name(game) if id == "retroarch" else changed(ProjectSettings.globalize_path("user://saves/" + game.system), since)


static func by_name(game: Game) -> PackedStringArray:
	var dir := RomResume.folder(game)
	var out := PackedStringArray()
	for f in DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray():
		# One that still waits for its place is no save yet, see SavePlace.
		if f.begins_with(game.path.get_file().get_basename() + ".") and not f.ends_with(SavePlace.PART):
			out.append(dir + "/" + f)
	return out


static func changed(dir: String, since: int) -> PackedStringArray:
	var out := PackedStringArray()
	var todo := [dir]
	var seen := 0
	while not todo.is_empty() and seen < MOST:
		var at: String = todo.pop_back()
		if not DirAccess.dir_exists_absolute(at):
			continue
		for f in DirAccess.get_files_at(at):
			seen += 1
			if FileAccess.get_modified_time(at + "/" + f) >= since:
				out.append(at + "/" + f)
		for d in DirAccess.get_directories_at(at):
			if d.to_lower() not in NOT_IN:
				todo.append(at + "/" + d)
	return out
