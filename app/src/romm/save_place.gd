class_name SavePlace
## Puts another save in the place of the one that is here, so that it can stop
## at any moment without a mix of both being left. First what is here is copied,
## then the other is written beside it, and only then each gets its name. Before
## that last step it is noted, so the next start can finish it. For a worker.

const PART := ".coming"


## Everything but the last step. `to` is `{ system, path, key, choice, states,
## here, files, state }`: `here` is `[save, state]` as it was looked at, `files`
## `{ ending: bytes }`, and `state` is empty or `{ file, md5 }`. Gives `[how,
## what is to be noted]`. `how` is "ok", "inuse" when somebody is writing here,
## or "full".
static func prepare(to: Dictionary) -> Array:
	var stem := SaveUnit.stem(to.path)
	var now := SaveUnit.read(to.system, to.path, to.key, to.choice, to.states)
	if [now.save, now.state] != to.here or now.why != "":
		return ["inuse", {}]
	var g := SaveUnit._game(to.system, to.path, to.key)
	if not SaveShelf.keep(to.system, stem, now.files, state_of(now, g, to.choice), "", now.at):
		return ["full", {}]
	var moves := []
	var good := true
	for end: String in to.files:
		var at := SaveUnit.file_of(to.system, stem, end)
		moves.append([at + PART, at])
		good = good and SafeFile.write(at + PART, to.files[end])
	for end: String in SaveUnit.ENDS[to.system]:
		# What the other one does not have would be a mix of both. A clock may
		# stay: without it the game asks what time it is.
		if not to.files.has(end) and (end != SaveUnit.CLOCK or to.files.is_empty()):
			moves.append(["", SaveUnit.file_of(to.system, stem, end)])
	var slot := -1
	if not to.state.is_empty():
		slot = now.slot if now.slot >= 0 else free_slot(g)
	if slot >= 0:
		var at := InGame.state_file("retroarch", g, slot)
		moves.append([at + PART, at])
		good = good and SaveShelf.copy(to.state.file, at + PART, to.state.md5)
		var has_shot := FileAccess.file_exists(to.state.file + ".png")
		# A picture of the state before would tell something wrong.
		moves.append([at + ".png" + PART if has_shot else "", at + ".png"])
		good = good and (not has_shot or SaveShelf.copy(to.state.file + ".png", at + ".png" + PART))
	if not good:
		drop(moves)
		return ["full", {}]
	_reach_disk()
	return ["ok", {"moves": moves, "slot": slot, "system": to.system, "path": to.path, "key": to.key, "choice": to.choice, "states": to.states}]


static func drop(moves: Array) -> void:
	for m: Array in moves:
		if m[0] != "" and FileAccess.file_exists(m[0]):
			DirAccess.remove_absolute(m[0])


static func state_of(now: SaveUnit.Here, g: Game, choice: String) -> Dictionary:
	return {"file": InGame.state_file("retroarch", g, now.slot), "slot": now.slot, "choice": choice, "md5": now.state} if now.state != "" else {}


## One the player has nothing in, or -1. States of their own are never written
## over.
static func free_slot(g: Game) -> int:
	for n in range(InGame.SLOTS.retroarch[0], InGame.SLOTS.retroarch[1] + 1):
		if not FileAccess.file_exists(InGame.state_file("retroarch", g, n)):
			return n
	return -1


## The last step, as noted by `prepare`. It can run twice. Gives `[save,
## state]` of what is here then, or nothing when it did not work.
static func finish(p: Dictionary) -> Array:
	if not is_note(p):
		return []
	for m: Array in p.moves:
		if m[0] == "":
			if FileAccess.file_exists(m[1]):
				DirAccess.remove_absolute(m[1])
		elif FileAccess.file_exists(m[0]):
			if DirAccess.rename_absolute(m[0], m[1]) != OK:
				# The save comes first, so there is no state without it.
				drop(p.moves)
				return []
	if int(p.slot) >= 0:
		var g := SaveUnit._game(p.system, p.path, p.key)
		_make_newest(g, p.choice, int(p.slot))
		RomResume.note(p.choice, g, int(p.slot))
	_reach_disk()
	var now := SaveUnit.read(p.system, p.path, p.key, p.choice, p.states)
	return [now.save, now.state]


## A game starts at its newest state. If the clock was ahead once, another one
## would seem to be that.
static func _make_newest(g: Game, choice: String, slot: int) -> void:
	var newest := InGame.first_slot(choice, g)
	if newest != slot and OS.get_name() == "Linux":
		OS.execute("touch", ["-d", "@%d" % (InGame.saved_at("retroarch", g, newest) + 1), InGame.state_file("retroarch", g, slot)])


static func is_note(p: Dictionary) -> bool:
	if not (p.get("moves") is Array and p.get("system") is String and SaveUnit.ENDS.has(p.system) and p.get("path") is String and p.get("key") is String and p.get("choice") is String and p.get("states") is bool and (p.get("slot") is int or p.get("slot") is float)):
		return false
	var ours := ProjectSettings.globalize_path("user://saves/%s/" % p.system)
	return p.moves.all(func(m: Variant) -> bool: return m is Array and m.size() == 2 and m[0] is String and m[1] is String and (m[0] == "" or m[0] == m[1] + PART) and ProjectSettings.globalize_path(m[1]).begins_with(ours) and not m[1].contains("/../"))


## The battery can run out right after this. Not for long: a slow card may have
## much else to write.
static func _reach_disk() -> void:
	if OS.get_name() == "Linux":
		OS.execute("timeout", ["5", "sync", "-f", ProjectSettings.globalize_path("user://")])
