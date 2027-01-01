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
			by_id[id] = {"id": id, "name": Emulators.name_of(id), "systems": [] as Array[String], "games": 0, "package": Emulators.package(id)}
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


## Systems with games that miss a BIOS file they cannot do without.
static func bios(library: RomLibrary) -> Array[String]:
	return library.systems().filter(func(system: String) -> bool: return library.state_of(system)[0] == "bios")


## Ids of emulators that are here, needed, and start with the player's own earlier settings.
static func used_before(library: RomLibrary) -> Array[String]:
	var out: Array[String] = []
	for system in library.systems():
		for g in library.of(system):
			var id := Emulators.program_of(Emulators.choice_for(g, library.installed))
			if id not in out and Emulators.can_use_ours(id) and not Emulators.uses_ours(id):
				out.append(id)
	return out
