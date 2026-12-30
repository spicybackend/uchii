extends RefCounted
## Opening Uchii when Game Mode starts.

var t: SceneTree


func _init(runner: SceneTree) -> void:
	t = runner


func run() -> void:
	stops_listening()
	t.eq([GameModeStart.run_number(4137619301), GameModeStart.run_number(3000000001), GameModeStart.run_number(1)], ["17770939581126934528", "12884901892328521728", "4328521728"], "the number Steam opens a shortcut by")
	service()
	running()


func service() -> void:
	if WindowsEmulators.is_here():
		return
	var at := OS.get_user_data_dir() + "/test_units"
	t.wipe(at)
	t.eq(GameModeStart.is_on(at), false, "off at first")
	GameModeStart.set_on(true, at, "/home/me/a \"b\" 100% $x/uchii")
	t.eq(GameModeStart.is_on(at), true, "on")
	var text := FileAccess.get_file_as_string(at + "/graphical-session.target.wants/" + GameModeStart.UNIT)
	t.eq(text.contains("ExecStart=\"/home/me/a \\\"b\\\" 100%% $$x/uchii\" --headless -- --with-game-mode\n"), true, "the link leads to it, and odd names stay whole")
	GameModeStart.set_on(true, at, "/new/uchii")
	t.eq(FileAccess.get_file_as_string(at + "/" + GameModeStart.UNIT).contains("\"/new/uchii\""), true, "again is no problem")
	t.put(at + "/other.service", "x")
	GameModeStart.set_on(false, at)
	t.eq([GameModeStart.is_on(at), Array(DirAccess.get_files_at(at)), DirAccess.get_files_at(at + "/graphical-session.target.wants").size()], [false, ["other.service"], 0], "off leaves nothing of ours, and the rest alone")
	t.wipe(at)


func running() -> void:
	const STEAM := "/home/me/.local/share/Steam/steamrt64/steam -srt-logger-opened -gamepadui -steamos3"
	var see := func(commands: Array) -> Array:
		var all := {}
		for c: String in commands:
			all[all.size() + 1] = {"parent": 1, "command": c}
		return GameModeStart.look(all).values()
	t.eq(see.call(["/usr/bin/gamescope --steam", "/usr/bin/bash /usr/share/x steam -gamepadui"]), [true, false, false], "Steam is not there yet")
	t.eq(see.call(["/usr/bin/gamescope --steam", STEAM]), [true, true, false], "now it is")
	t.eq(see.call(["plasmashell", "/home/me/.local/share/Steam/steamrt64/steam -silent"]), [false, false, false], "the desktop")
	t.eq(see.call(["gamescope-wl", STEAM, "/x/reaper SteamLaunch AppId=12 -- game"]), [true, true, true], "the player was faster")


## Uchii waits for the thread that hears the buttons before it ends.
func stops_listening() -> void:
	if WindowsEmulators.is_here():
		return
	var bin := OS.get_user_data_dir() + "/test-listen"
	t.put(bin + "/gdbus", "#!/bin/sh\necho ready\nexec sleep 30\n")
	OS.execute("chmod", ["+x", bin + "/gdbus"])
	var io := OS.execute_with_pipe("env", ["PATH=%s:%s" % [bin, OS.get_environment("PATH")], "sh", "-c", ButtonMap.LISTEN_SCRIPT, str(OS.get_process_id()), ButtonMap.BUS])
	var pipe: FileAccess = io.stdio
	t.eq(pipe.get_line(), "ready", "it listens")
	var start := Time.get_ticks_msec()
	ButtonMap.stop_listening(io.pid)
	pipe.get_line()
	t.eq([pipe.get_error() != OK, Time.get_ticks_msec() - start < 5000], [true, true], "and nothing is left that Uchii would wait for")
	t.wipe(bin)
