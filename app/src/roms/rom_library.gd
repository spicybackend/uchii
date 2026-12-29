class_name RomLibrary
extends Node
## The ROM games, BIOS files and emulators found on this computer, and what of
## it goes on the home screen. Looking happens on a worker.

signal changed

var roms: Array[Game] = []
## See RomScan.
var unclear := {}
## Known BIOS files and the ones that are here, see Bios.
var known: Array[Bios.Entry] = []
var bios := {}
## The emulators that are here, see Emulators.
var installed := {}
var plays := RomPlays.new()
## The player's RomM server, or null. What is only there is in `shown` and
## nowhere else: `roms` and `of` are what is on this computer.
var romm: RommLibrary
## False until the first look is done.
var ready_once := false

var _busy := false
var _again := false
var _by_system := {}


func look() -> void:
	if _busy:
		_again = true
		return
	_busy = true
	# Settings are read here: they belong to the main thread.
	var answers: Dictionary = Prefs.read("roms/answers").duplicate()
	var covers := Accounts.has("steamgriddb") and bool(Prefs.read("art/covers"))
	var pinned: Array = Prefs.read("roms/pinned").duplicate()
	WorkerThreadPool.add_task(func() -> void:
		var t := Time.get_ticks_msec()
		var s := RomScan.scan(RomPlaces.games(), answers)
		for g in s.games:
			SteamGrid.dress(g, covers)
		RomCovers.dress(s.games)
		RommRecord.dress(s.games)
		# Only those on the home screen can be sorted by when they came.
		var at_home: Array[Game] = []
		for g in s.games:
			if g.key() in pinned:
				g.folder = g.path
				at_home.append(g)
		GameLibrary.date(at_home)
		var list := Bios.list()
		var found := Bios.find(RomPlaces.bios(), list)
		var emulators := Emulators.find()
		print("%d ROM games in %d ms, %d BIOS files, emulators: %s" % [s.games.size(), Time.get_ticks_msec() - t, found.size(), emulators.keys()])
		_looked.call_deferred(s, list, found, emulators))


func _looked(s: RomScan, list: Array[Bios.Entry], found: Dictionary, emulators: Dictionary) -> void:
	_busy = false
	roms = s.games
	unclear = s.unclear
	known = list
	bios = found
	installed = emulators
	plays.dress(roms)
	roms.sort_custom(func(a: Game, b: Game) -> bool: return a.title.naturalnocasecmp_to(b.title) < 0)
	_by_system.clear()
	for g in roms:
		if not _by_system.has(g.system):
			_by_system[g.system] = [] as Array[Game]
		_by_system[g.system].append(g)
	ready_once = true
	changed.emit()
	if _again:
		_again = false
		look()


## The systems with games, in the order of RomSystems.
func systems() -> Array[String]:
	var out: Array[String] = []
	out.assign(RomSystems.ALL.keys().filter(func(id: String) -> bool: return _by_system.has(id)))
	return out


func of(system: String) -> Array[Game]:
	return _by_system.get(system, [] as Array[Game])


## Those and the systems that are only on the player's server.
func systems_shown() -> Array[String]:
	var out: Array[String] = []
	var away := romm.systems() if romm else ([] as Array[String])
	out.assign(RomSystems.ALL.keys().filter(func(id: String) -> bool: return _by_system.has(id) or id in away))
	return out


## The games of a system for its page, here or on the server, by title.
func shown(system: String) -> Array[Game]:
	var here := of(system)
	var away := romm.of(system) if romm else ([] as Array[Game])
	if away.is_empty():
		return here
	var out: Array[Game] = []
	var i := 0
	for g in here:
		while i < away.size() and away[i].title.naturalnocasecmp_to(g.title) < 0:
			out.append(away[i])
			i += 1
		out.append(g)
	out.append_array(away.slice(i))
	return out


## The tile of a system, with how many games it has.
func tile(id: String) -> Game:
	var t := Game.new()
	t.store = "system"
	t.id = id
	t.system = id
	t.title = RomSystems.name_of(id)
	for g in of(id):
		t.count += 1
		t.minutes += g.minutes
		t.last_played = maxi(t.last_played, g.last_played)
	t.away = romm.of(id).size() if romm else 0
	return t


## A tile for each system, and the games the player pinned.
func tiles() -> Array[Game]:
	var out: Array[Game] = []
	for id in systems_shown():
		if Emulators.choices(id).is_empty():
			# Nothing could start its games yet.
			continue
		var t := tile(id)
		SteamGrid.dress(t, false)
		out.append(t)
	var pinned: Array = Prefs.read("roms/pinned")
	for g in roms:
		if g.key() in pinned:
			out.append(g)
	return out


func is_pinned(g: Game) -> bool:
	return g.key() in Prefs.read("roms/pinned")


func pin(g: Game, on: bool) -> void:
	var all: Array = Prefs.read("roms/pinned").filter(func(k: Variant) -> bool: return k != g.key())
	if on:
		all.append(g.key())
	Prefs.write("roms/pinned", all)
	changed.emit()


## `[level, text]`: "ready", "some" when only a few games need more, or what is
## missing: "emulator", "own" or "bios".
func state_of(system: String) -> Array:
	var all := Emulators.choices(system)
	if all.is_empty():
		return ["own", "Choose an emulator you installed yourself"]
	var here := all.filter(func(c: String) -> bool: return installed.has(Emulators.program_of(c)))
	if here.is_empty():
		return ["emulator", "Needs an emulator"]
	# An emulator the player added, or set up, has its own BIOS files.
	if not Emulators.uses_ours(Emulators.program_of(here[0])):
		return ["ready", "Ready"]
	var b: Variant = Bios.status(system, known, bios)
	if b == null or b[0] == "ready":
		return ["ready", "Ready"]
	return ["bios" if b[0] == "missing" else "some", b[1]]
