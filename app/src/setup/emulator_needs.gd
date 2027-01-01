class_name EmulatorNeeds
## Which emulators the games here need, for the first setup and for doing it
## again. Everything comes from the last look of RomLibrary, so asking is cheap.


## What the games here need to start. Missing ones first by number of games.
## Each: { id, name, systems: Array[String], games: int, package: String }, package "" when Uchii cannot install it.
static func missing(library: RomLibrary) -> Array[Dictionary]:
	var by_id := {}
	for system in library.systems():
		if library.state_of(system)[0] != "emulator":
			continue
		var id := _wanted(system)
		if id == "":
			continue
		if not by_id.has(id):
			by_id[id] = {"id": id, "name": Emulators.name_of(id), "systems": [] as Array[String], "games": 0, "package": Emulators.package(id) if FlatpakInstall.is_possible() else ""}
		by_id[id].systems.append(system)
		by_id[id].games += library.of(system).size()
	var out: Array[Dictionary] = []
	out.assign(by_id.values())
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.games > b.games or (a.games == b.games and a.name < b.name))
	return out


## The emulator to install for a system: the first Uchii would start it with.
## "" when it names none.
static func _wanted(system: String) -> String:
	var run: Array = RomSystems.ALL[system].run
	return "" if run.is_empty() else Emulators.program_of(run[0])


## [system, games] of those that can start now.
static func ready(library: RomLibrary) -> Array:
	var out := []
	for system in library.systems():
		if library.state_of(system)[0] in ["ready", "some"]:
			out.append([system, library.of(system).size()])
	return out


## Systems with games that Uchii has no emulator to offer for, also when one the
## player added is gone.
static func own(library: RomLibrary) -> Array[String]:
	var out: Array[String] = []
	for system in library.systems():
		var how: String = library.state_of(system)[0]
		if how == "own" or (how == "emulator" and _wanted(system) == ""):
			out.append(system)
	return out


## Systems with games that miss a BIOS file they cannot do without. Also those
## whose emulator is missing too: it starts with Uchii's settings once it is here.
static func bios(library: RomLibrary) -> Array[String]:
	var out: Array[String] = []
	for system in library.systems():
		var how: String = library.state_of(system)[0]
		var comes := _wanted(system) if how == "emulator" else ""
		if how == "bios" or (comes != "" and Emulators.uses_ours(comes) and not Bios.can_start(system, library.known, library.bios)):
			out.append(system)
	return out


## Ids of emulators that are here, needed, and start with the player's own earlier settings.
static func used_before(library: RomLibrary) -> Array[String]:
	var chosen: Dictionary = Prefs.read("emulators/for_game")
	var needed: Array[String] = []
	for system in library.systems():
		var is_asked := false
		for g in library.of(system):
			# All games without a choice of their own start the same way.
			var has_own := not chosen.is_empty() and chosen.has(g.key())
			if is_asked and not has_own:
				continue
			is_asked = is_asked or not has_own
			var id := Emulators.program_of(Emulators.choice_for(g, library.installed))
			if id not in needed:
				needed.append(id)
	var out: Array[String] = []
	for id in needed:
		if Emulators.can_use_ours(id) and not Emulators.uses_ours(id) and Emulators.has_settings(id):
			out.append(id)
	return out
