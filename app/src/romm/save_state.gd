class_name SaveState
## Which state goes along with a save, and where one from the server is put.
## Everything else about saves asks here, so only this file knows how Uchii
## keeps states.


## `{ file, slot }` of the newest state that still belongs to what the game
## itself has saved, or nothing: from when the game closed, or from a slot.
static func find(choice: String, game: Game) -> Dictionary:
	if choice == Pcsx2State.ID:
		var place_ := Pcsx2State.place(game)
		return {"file": place_, "slot": InGame.CLOSED} if place_ != "" else {}
	var closed := KeptStart.newest(choice, game)
	if closed != "":
		return {"file": closed, "slot": InGame.CLOSED}
	var slot := RomResume.counts(choice, game)
	return {"file": InGame.state_file("retroarch", game, slot), "slot": slot} if slot >= 0 else {}


## What a server calls it. "" when that cannot be told.
static func word(choice: String, file: String, md5: String) -> String:
	return Pcsx2State.word(file, md5) if choice == Pcsx2State.ID else md5


## `{ file, slot }` where the one from the server goes: where a game's own place
## is kept as it closes, so the player's slots are never touched. What is there
## steps back, as at every close.
static func place(_choice: String, game: Game) -> Dictionary:
	KeptState.step_back(game)
	return {"file": KeptState.file(game), "slot": InGame.CLOSED}


## It is there now, together with its save. `disc`: for PCSX2, see Pcsx2State.
static func took(choice: String, game: Game, _slot: int, disc := "") -> void:
	var newest := InGame.saved_at("retroarch", game, InGame.first_slot(choice, game)) if choice != Pcsx2State.ID else Pcsx2State._slot_at(disc)
	if newest > FileAccess.get_modified_time(KeptState.file(game)):
		# A game starts at its newest state. If the clock was ahead once, one in
		# a slot would seem to be that.
		if WindowsHelper.is_here():
			WindowsHelper.run(["time", str(newest + 1), KeptState.file(game)])
		elif not WindowsEmulators.is_here():
			OS.execute("touch", ["-d", "@%d" % (newest + 1), ButtonMap.for_shell(KeptState.file(game))])
	KeptState.took(choice, game, disc)


## The game did not start with it, so it is not tried again.
static func forget(game: Game) -> void:
	KeptState.forget(game)
	RomResume.forget(game)
