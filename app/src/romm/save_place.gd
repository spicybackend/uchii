class_name SavePlace
## Puts another save in the place of the one that is here, so that it can stop
## at any moment without a mix of both being left. First what is here is copied,
## then the other is written beside it, and only then each gets its name. Before
## that last step it is noted, so the next start can finish it. For a worker.

const PART := ".coming"


## Everything but the last step. `to` is `{ system, path, key, choice, states,
## here, files, state }`: `here` is `[save, state]` as it was looked at, `files`
## `{ ending: bytes }`, and `state` is empty or `{ file, md5 }`. It can have
## `spare` too, see SaveShelf.keep. Gives `[how, what is to be noted]`. `how` is
## "ok", "inuse" when somebody is writing here, or "full".
static func prepare(to: Dictionary) -> Array:
	var stem := SaveUnit.stem(to.path)
	# The state is copied also when it does not go to the server: it will not fit
	# the other save.
	var now := SaveUnit.read(to.system, to.path, to.key, to.choice, true)
	if now.why in [SaveUnit.UNREAD, Ps2Saves.AWAY]:
		return [now.why, {}]
	if [now.save, now.state if to.states else ""] != to.here or now.why != "":
		return ["inuse", {}]
	var g := SaveUnit._game(to.system, to.path, to.key)
	if not SaveShelf.keep(to.system, stem, now.files, state_of(now, to.choice), "", now.at, to.get("spare", "")):
		return ["full", {}]
	var card := {}
	if to.system == "ps2" and SaveUnit.mark(to.files) != now.save:
		var got := Ps2Saves.prepare(to.path, to.files.get(SaveUnit.PACK, PackedByteArray()), now.save)
		if got[0] != "ok":
			return got
		card = got[1]
	# Asked before anything new lies beside the save.
	var place := SaveState.place(to.choice, g) if not to.state.is_empty() else {}
	var moves := []
	var good := true
	for end: String in to.files if to.system != "ps2" else {}:
		var at := SaveUnit.file_of(to.system, stem, end)
		moves.append([at + PART, at])
		good = good and SafeFile.write(at + PART, to.files[end])
	for end: String in SaveUnit.ENDS[to.system] if to.system != "ps2" else []:
		# What the other one does not have would be a mix of both. A clock may
		# stay: without it the game asks what time it is.
		if not to.files.has(end) and (end != SaveUnit.CLOCK or to.files.is_empty()):
			moves.append(["", SaveUnit.file_of(to.system, stem, end)])
	var slot := -1
	if not place.is_empty():
		slot = place.slot
		var at: String = place.file
		moves.append([at + PART, at])
		good = good and SaveShelf.copy(to.state.file, at + PART, to.state.md5)
		var has_shot := FileAccess.file_exists(to.state.file + ".png")
		# A picture of the state before would tell something wrong.
		moves.append([at + ".png" + PART if has_shot else "", at + ".png"])
		good = good and (not has_shot or SaveShelf.copy(to.state.file + ".png", at + ".png" + PART))
	if not good:
		drop(moves)
		if not card.is_empty():
			Ps2Saves._drop(card.card + PART)
		return ["full", {}]
	_reach_disk()
	return ["ok", {"save": SaveUnit.mark(to.files), "moves": moves, "card": card, "slot": slot, "system": to.system, "path": to.path, "key": to.key, "choice": to.choice, "states": to.states, "disc": to.state.get("disc", "")}]


## Gives up what `prepare` made.
static func give_up(p: Dictionary) -> void:
	drop(p.moves)
	if Ps2Saves.is_note(p.get("card")):
		Ps2Saves._drop(p.card.card + PART)


static func drop(moves: Array) -> void:
	for m: Array in moves:
		if m[0] != "" and FileAccess.file_exists(m[0]):
			DirAccess.remove_absolute(m[0])


static func state_of(now: SaveUnit.Here, choice: String) -> Dictionary:
	return {"file": now.state_file, "slot": now.slot, "choice": choice, "md5": now.state_md5, "disc": now.disc} if now.state != "" else {}


## The last step, as noted by `prepare`. It can run twice. Gives `[save,
## state]` of what is here then, or nothing when it did not work. If it has to be
## finished later, `p` has `then` after that: what is in each place now.
static func finish(p: Dictionary) -> Array:
	if not is_note(p):
		return []
	# The card first: if somebody is at it, nothing else changes either.
	var then: Variant = p.get("then")
	p.erase("then")
	if p.get("card") is Dictionary and not p.card.is_empty() and not Ps2Saves.finish(p.card):
		# It leaves the new card only when that may be the only whole one.
		if FileAccess.file_exists(p.card.card + PART):
			p.then = _sums(p.moves)
		else:
			drop(p.moves)
		return []
	if then is Dictionary and then != _sums(p.moves):
		# The player has gone on since, and that counts for more.
		drop(p.moves)
		return []
	for m: Array in p.moves:
		if m[0] == "":
			if FileAccess.file_exists(m[1]):
				DirAccess.remove_absolute(m[1])
		elif FileAccess.file_exists(m[0]):
			if not SafeFile.move(m[0], m[1]):
				# On Windows the old one can be gone by now. Nor may half of
				# them be new.
				if SafeFile.in_two_steps and (SafeFile.is_lost(FileAccess.file_exists(m[1]), true) or p.moves.any(func(o: Array) -> bool: return o[0] != "" and not FileAccess.file_exists(o[0]))):
					p.then = _sums(p.moves)
					return []
				# The save comes first, so there is no state without it.
				drop(p.moves)
				return []
	# If this note could not be taken back after the last time, the player has
	# gone on since. That is neither what came nor what its state belongs to.
	if p.get("save") is String and SaveUnit.read(p.system, p.path, p.key, p.choice, false).save != p.save:
		return []
	if int(p.slot) >= 0:
		var g := SaveUnit._game(p.system, p.path, p.key)
		SaveState.took(p.choice, g, int(p.slot), StoreFiles.text(p, "disc"))
	_reach_disk()
	var now := SaveUnit.read(p.system, p.path, p.key, p.choice, p.states)
	return [now.save, now.state] if now.why != SaveUnit.UNREAD else []


## `{ path: MD5, or "" when there is none }` of the places themselves.
static func _sums(moves: Array) -> Dictionary:
	var out := {}
	for m: Array in moves:
		out[m[1]] = FileAccess.get_md5(m[1]) if FileAccess.file_exists(m[1]) else ""
	return out


static func is_note(p: Dictionary) -> bool:
	if not (p.get("moves") is Array and p.get("system") is String and SaveUnit.ENDS.has(p.system) and p.get("path") is String and p.get("key") is String and p.get("choice") is String and p.get("states") is bool and (p.get("slot") is int or p.get("slot") is float)):
		return false
	if p.get("card") is Dictionary and not p.card.is_empty() and not Ps2Saves.is_note(p.card):
		return false
	var ours := ProjectSettings.globalize_path("user://saves/%s/" % p.system)
	return p.moves.all(func(m: Variant) -> bool: return m is Array and m.size() == 2 and m[0] is String and m[1] is String and (m[0] == "" or m[0] == m[1] + PART) and ProjectSettings.globalize_path(m[1]).begins_with(ours) and not m[1].contains("/../"))


## The battery can run out right after this. Not for long: a slow card may have
## much else to write.
static func _reach_disk() -> void:
	if OS.get_name() == "Linux":
		OS.execute("timeout", ["5", "sync", "-f", ButtonMap.for_shell(ProjectSettings.globalize_path("user://"))])
