class_name Launcher
## Starts a game through the program it belongs to. Steam and Heroic do the
## rest: Proton, cloud saves, updates.

## Started from Steam, Uchii inherits its overlay and libraries. The programs
## it starts must not run with those.
const CLEAN: Array[String] = ["env", "-u", "LD_PRELOAD", "-u", "LD_LIBRARY_PATH"]


## The command for `g`, given a way to tell which programs are here.
static func command(g: Game, has: Callable) -> PackedStringArray:
	return PackedStringArray(CLEAN + (_heroic(g, has) if g.store == "epic" else _steam(g, has)))


static func link(g: Game) -> String:
	if g.store == "epic":
		return "heroic://launch?appName=%s&runner=legendary" % g.id
	return "steam://rungameid/" + g.id


## The process started, or 0 when nothing could be.
static func launch(g: Game) -> int:
	if not Game.safe_id(g.id):
		return 0
	if OS.get_name() == "Windows":
		return -1 if OS.shell_open(link(g)) == OK else 0
	var c := command(g, _on_path)
	return maxi(0, OS.create_process(c[0], c.slice(1)))


static func _steam(g: Game, has: Callable) -> Array[String]:
	if has.call("steam"):
		return ["steam", link(g)]
	if has.call("flatpak"):
		return ["flatpak", "run", "com.valvesoftware.Steam", link(g)]
	return ["xdg-open", link(g)]


## The same command Heroic writes for its own Steam shortcuts. With --no-gui
## it stays out of sight and ends when the game does.
static func _heroic(g: Game, has: Callable) -> Array[String]:
	var how: Array[String] = ["--no-gui", "--no-sandbox", link(g)]
	if g.via == "flatpak":
		var run: Array[String] = ["flatpak", "run", HeroicLibrary.FLATPAK]
		return run + how
	if has.call("heroic"):
		var native: Array[String] = ["heroic"]
		return native + how
	return ["xdg-open", link(g)]


static func _on_path(program: String) -> bool:
	for dir in OS.get_environment("PATH").split(":", false):
		if FileAccess.file_exists(dir + "/" + program):
			return true
	return false
