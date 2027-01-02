extends Node
## Opens the home screen, or with `-- --panel` only the quick settings, over a
## game. With `-- --steam-art` it only gives our shortcut in Steam its pictures;
## install.sh does that. With `-- --with-game-mode` it asks Steam for the home
## screen, see GameModeStart. With `-- --go-on` it sets a game going that an
## Uchii that died has left standing, see GamePause.


func _ready() -> void:
	if "--steam-art" in OS.get_cmdline_user_args():
		SteamShelf.dress()
		get_tree().quit()
		return
	if "--with-game-mode" in OS.get_cmdline_user_args():
		add_child(GameModeStart.new())
		return
	if GamePause.WORD in OS.get_cmdline_user_args():
		GamePause.settle()
		get_tree().quit()
		return
	if "--panel" not in OS.get_cmdline_user_args():
		SetupReset.finish()
		Problems.listen()
	var to: Node = PanelWindow.new() if "--panel" in OS.get_cmdline_user_args() else load("res://main.tscn").instantiate()
	add_child(to)
	# Past the window, which adds that this is a debug build, see build.sh.
	DisplayServer.window_set_title.call_deferred("Uchii")
