class_name SaveState
## Which state goes along with a save, and where one from the server is put.
## Everything else about saves asks here, so only this file knows how Uchii
## keeps states.


## `{ file, slot }` of the state that was saved last and still belongs to what
## the game itself has saved, or nothing.
static func find(choice: String, game: Game) -> Dictionary:
	var slot := RomResume.counts(choice, game)
	return {"file": InGame.state_file("retroarch", game, slot), "slot": slot} if slot >= 0 else {}


## `{ file, slot }` where the one from the server goes, or nothing when there is
## no room. It takes the place of the one that `find` gave, as that was put
## aside. Other states are the player's own, and never written over.
static func place(choice: String, game: Game) -> Dictionary:
	var now := find(choice, game)
	if not now.is_empty():
		return now
	for n in range(InGame.SLOTS.retroarch[0], InGame.SLOTS.retroarch[1] + 1):
		if not FileAccess.file_exists(InGame.state_file("retroarch", game, n)):
			return {"file": InGame.state_file("retroarch", game, n), "slot": n}
	return {}


## It is there now, together with its save.
static func took(choice: String, game: Game, slot: int) -> void:
	var newest := InGame.first_slot(choice, game)
	if newest != slot and OS.get_name() == "Linux":
		# A game starts at its newest state. If the clock was ahead once,
		# another one would seem to be that.
		OS.execute("touch", ["-d", "@%d" % (InGame.saved_at("retroarch", game, newest) + 1), InGame.state_file("retroarch", game, slot)])
	RomResume.note(choice, game, slot)


## The game did not start with it, so it is not tried again.
static func forget(game: Game) -> void:
	RomResume.forget(game)
