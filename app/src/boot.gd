extends Node
## Opens the home screen, or with `-- --panel` only the quick settings, over a
## game. With `-- --steam-art` it only gives our shortcut in Steam its pictures;
## install.sh does that.


func _ready() -> void:
	if "--steam-art" in OS.get_cmdline_user_args():
		SteamShelf.dress()
		get_tree().quit()
		return
	var to: Node = PanelWindow.new() if "--panel" in OS.get_cmdline_user_args() else load("res://main.tscn").instantiate()
	add_child(to)
