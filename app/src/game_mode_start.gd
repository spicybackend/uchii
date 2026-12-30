class_name GameModeStart
extends Node
## Opens Uchii when Game Mode starts, if the player wants that. Steam has no
## setting for it, so it is a small service of the player's own systemd: it runs
## `uchii --headless -- --with-game-mode`, which waits until Steam shows itself,
## asks it for Uchii as if it was picked in the library, and ends.
##
## Whether it is on is only whether the service is there, so nothing can differ.

const UNIT := "uchii-game-mode.service"
## Without Game Mode, as on the desktop, it gives up soon. With it Steam may be
## getting an update first.
const NO_GAME_MODE := 20.0
const NO_STEAM := 600.0
## Steam does not listen in its first moments, so it is asked again.
const TRIES := 3
const ANSWER := 15.0


static func folder() -> String:
	var config := OS.get_environment("XDG_CONFIG_HOME")
	return (config if config != "" else OS.get_environment("HOME") + "/.config") + "/systemd/user"


static func _link(at: String) -> String:
	return at + "/graphical-session.target.wants/" + UNIT


static func is_on(at := folder()) -> bool:
	return FileAccess.file_exists(at + "/" + UNIT) and FileAccess.file_exists(_link(at))


## Steam can only open what is in its library.
static func is_possible() -> bool:
	return OS.get_name() == "Linux" and (is_on() or (ButtonMap.can_cover_games() and OS.has_feature("template") and number() != ""))


static func set_on(on: bool, at := folder(), exe := OS.get_executable_path()) -> void:
	var link := _link(at)
	DirAccess.remove_absolute(link)
	DirAccess.remove_absolute(at + "/" + UNIT)
	if on:
		DirAccess.make_dir_recursive_absolute(link.get_base_dir())
		var f := FileAccess.open(at + "/" + UNIT, FileAccess.WRITE)
		if f == null:
			print("game mode: the service cannot be written")
			return
		f.store_string(unit(exe))
		f.close()
		DirAccess.open(at).create_link("../" + UNIT, link)
	if at == folder():
		# Otherwise it would only count after the next restart.
		OS.create_process("env", ["-u", "LD_PRELOAD", "-u", "LD_LIBRARY_PATH", "systemctl", "--user", "daemon-reload"])


static func unit(exe: String) -> String:
	var quoted := exe.replace("\\", "\\\\").replace("\"", "\\\"").replace("%", "%%").replace("$", "$$")
	return "\n".join(["# Uchii wrote this. Turn it off in Uchii: Settings > Home screen > Open Uchii when Game Mode starts.",
		"[Unit]", "Description=Open Uchii when Game Mode starts", "After=graphical-session.target", "PartOf=graphical-session.target", "",
		"[Service]", "ExecStart=\"%s\" --headless -- --with-game-mode" % quoted, "TimeoutStopSec=3", "",
		"[Install]", "WantedBy=graphical-session.target", ""])


## The number `steam://rungameid/` takes for our shortcut, "" without one.
static func number(roots := SteamLibrary.roots(), exe := OS.get_executable_path()) -> String:
	for root in roots:
		var users := root + "/userdata"
		for user in DirAccess.get_directories_at(users) if DirAccess.dir_exists_absolute(users) else PackedStringArray():
			var file := "%s/%s/config/shortcuts.vdf" % [users, user]
			if not FileAccess.file_exists(file):
				continue
			for id in SteamShelf.shortcuts(FileAccess.get_file_as_bytes(file), exe):
				return run_number(id.to_int())
	return ""


## The number of the shortcut in the upper half and Steam's mark for shortcuts
## in the lower one. Too large for Godot's numbers, so in two parts.
static func run_number(id: int) -> String:
	const PART := 1_000_000_000
	var low := id * (4294967296 % PART) + 0x02000000
	@warning_ignore("integer_division")
	return "%d%09d" % [id * 4 + low / PART, low % PART]


func _ready() -> void:
	await _open()
	get_tree().quit()


func _open() -> void:
	var ours := number()
	if ours == "":
		print("game mode: Uchii is not in Steam")
		return
	var from := Time.get_ticks_msec()
	while true:
		var seconds := (Time.get_ticks_msec() - from) / 1000.0
		var all := GameCloser._processes()
		var now := look(all)
		if now.game or seconds > (NO_STEAM if now.game_mode else NO_GAME_MODE):
			print("game mode: %s" % ("something runs already" if now.game else "no Game Mode" if not now.game_mode else "Steam did not show"))
			return
		if now.steam and GameCloser._numbers(GameCloser._run("xprop", ["-display", ":0", "-root"]), "GAMESCOPE_FOCUSED_APP") == ([GameCloser.STEAM_APP] as Array[int]):
			break
		await get_tree().create_timer(1.0).timeout
	for i in TRIES:
		print("game mode: asking Steam for Uchii")
		OS.create_process("env", ["-u", "LD_PRELOAD", "-u", "LD_LIBRARY_PATH", "DISPLAY=:0", "steam", "steam://rungameid/" + ours])
		for second in int(ANSWER):
			await get_tree().create_timer(1.0).timeout
			if look(GameCloser._processes()).game:
				print("game mode: open after %d s" % ((Time.get_ticks_msec() - from) / 1000))
				return
	print("game mode: Steam did not open it")


## What runs. `game`: Steam started something, Uchii or a game, so there is
## nothing left to do.
static func look(all: Dictionary) -> Dictionary:
	var out := {"game_mode": false, "steam": false, "game": false}
	for p: int in all:
		var command: String = all[p].command
		var program := command.get_slice(" ", 0).get_file()
		if program in ["gamescope", "gamescope-wl"]:
			out.game_mode = true
		elif program == "steam" and command.contains(" -gamepadui"):
			out.steam = true
		elif program == "reaper" and command.contains(" SteamLaunch AppId="):
			out.game = true
	return out
