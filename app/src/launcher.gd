class_name Launcher
## Starts a game through the program it belongs to. Steam, Epic's
## launcher and Heroic do the rest: Proton, cloud saves, updates.

## Started from Steam, Uchii inherits its overlay and libraries. The programs
## it starts must not run with those.
const CLEAN: Array[String] = ["env", "-u", "LD_PRELOAD", "-u", "LD_LIBRARY_PATH"]


## The command for `g`, given a way to tell which programs are here.
static func command(g: Game, has: Callable) -> PackedStringArray:
	return PackedStringArray(CLEAN + (_epic(g, has) if g.by_epic else _heroic(g, has) if g.by_heroic() else _steam(g, has)))


static func link(g: Game) -> String:
	if g.store == "xbox":
		return "shell:AppsFolder\\%s!%s" % [g.id, g.xbox_app]
	if g.by_epic:
		var parts := [g.epic_space, g.epic_item, g.id] if Game.safe_id(g.epic_space) and Game.safe_id(g.epic_item) else [g.id]
		return "com.epicgames.launcher://apps/%s?action=launch&silent=true" % "%3A".join(parts)
	if g.by_heroic():
		return "heroic://launch?appName=%s&runner=legendary" % g.id
	return "steam://rungameid/" + g.id


## The process started, -1 when there is none to tell, or 0 when nothing could
## be. `open`: what opens a link on Windows.
static func launch(g: Game, open: Callable = OS.shell_open) -> int:
	if not Game.safe_id(g.id) or (g.store == "xbox" and not Game.safe_id(g.xbox_app)):
		return 0
	if OS.get_environment("UCHII_START") == "off":
		return -1
	if OS.get_name() == "Windows":
		return -1 if open.call(link(g)) == OK else 0
	var c := command(g, _on_path)
	return maxi(0, OS.create_process(c[0], c.slice(1)))


static func _steam(g: Game, has: Callable) -> Array[String]:
	if has.call("steam"):
		return ["steam", link(g)]
	if has.call("flatpak"):
		return ["flatpak", "run", "com.valvesoftware.Steam", link(g)]
	return ["xdg-open", link(g)]


static func _epic(g: Game, has: Callable) -> Array[String]:
	if g.via == "flatpak":
		return ["flatpak", "run", EpicLibrary.FLATPAK, link(g)]
	if has.call("EpicGamesLauncher"):
		return ["EpicGamesLauncher", link(g)]
	# As an AppImage it can be anywhere, but it told the desktop where.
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
