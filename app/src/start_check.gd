class_name StartCheck
## Looks for signs that a store is working on a game that does not show yet.
## All of it takes a moment: for a worker.

## Steam's own marks in the file of a game: it wants an update, or is at one.
const UPDATING := 2 | 256 | 512 | 1024 | 65536 | 131072 | 262144 | 524288 | 1048576 | 2097152 | 4194304


## "busy" when something of the game runs, "updating" when its store has to
## update it first, "slow" while the store itself is only starting, or "" when
## nothing can be seen. `runs`: the program we started is still there.
static func look(g: Game, runs: bool) -> String:
	if OS.get_name() == "Linux" and is_seen(g, GameCloser._processes(), GameCloser._game_of, OS.get_process_id()):
		return "busy"
	# Heroic stays until its game ends. While it is there it is still working, on
	# an update or the first start.
	if runs and g.by_heroic():
		return "busy"
	if waits_for_update(g):
		return "updating"
	return "slow" if runs else ""


## `all` and `game_of` as in GameCloser.
static func is_seen(g: Game, all: Dictionary, game_of: Callable, me: int) -> bool:
	for pid: int in all:
		if pid == me:
			continue
		var command: String = all[pid].command + " "
		if g.store == "steam":
			# Steam's helper round each game, and what it prepares before.
			if command.contains("SteamLaunch AppId=%s " % g.id) or command.contains("/shadercache/%s/" % g.id):
				return true
		elif g.by_heroic() and (game_of.call(pid) == g.id or (command.contains("legendary") and command.contains(" %s " % g.id))):
			return true
		# Windows games have their path the other way round.
		if g.folder.length() > 3 and command.replace("\\", "/").contains(g.folder + "/"):
			return true
	return false


static func waits_for_update(g: Game) -> bool:
	if g.store == "steam":
		var file := "%s/appmanifest_%s.acf" % [g.folder.get_base_dir().get_base_dir(), g.id]
		return int(Vdf.block(Vdf.read(file), ["appstate"]).get("stateflags", "0")) & UPDATING != 0
	if g.by_epic:
		for one: Game in EpicLibrary.scan().games:
			if one.id == g.id:
				return one.needs_update
	return false


## What to tell the player, and no more than is known. `how`: as above, or
## "failed" when the program could not start, "ended" when it is gone again, and
## "silent" when nothing came for a minute.
static func words(g: Game, how: String) -> Activity.Past:
	var name_ := RommWords.title(g)
	var store := g.starts_in()
	match how:
		"updating": return Activity.past("wait", name_ + " needs an update first", store + " does that before it starts")
		"slow": return Activity.past("wait", name_ + " is not here yet", store + " is still opening")
		"failed": return Activity.past("bad", name_ + " did not start", store + " could not be opened")
		"ended": return Activity.past("bad", name_ + " did not start", store + " closed again without it")
	return Activity.past("bad", name_ + " did not start", store + " gave no answer. It may be asking you something there.")
