class_name WingetInstall
extends FlatpakInstall
## Installs an emulator on Windows with winget, which is part of it. winget
## checks each download. Some installers make Windows ask for permission.


## It is no usual file, so it cannot be opened to see whether it exists.
static func _is_here() -> bool:
	var dir := WindowsEmulators.named("LOCALAPPDATA") + "/Microsoft/WindowsApps"
	return DirAccess.dir_exists_absolute(dir) and "winget.exe" in DirAccess.get_files_at(dir)


## winget does not tell the size before.
func size_text(_what: String) -> String:
	return ""


func install(what: String) -> void:
	if id != "" or not Game.safe_id(what):
		return
	id = what
	progress = 0.0
	_said = ""
	changed.emit()
	_run_in_pipe("winget", ["install", "--id", what, "--exact", "--source", "winget", "--silent", "--accept-package-agreements", "--accept-source-agreements", "--disable-interactivity"])


func _how_far() -> float:
	return downloaded(_said)


## From the last "12.0 MB / 48.1 MB". The installing after it says nothing.
static func downloaded(text: String) -> float:
	const SIZE := {"B": 1.0, "KB": 1024.0, "MB": 1048576.0, "GB": 1073741824.0}
	var found := RegEx.create_from_string("([\\d.]+)\\s*([KMG]?B)\\s*/\\s*([\\d.]+)\\s*([KMG]?B)").search_all(text)
	if found.is_empty():
		return 0.0
	var m := found[-1]
	return clampf(m.get_string(1).to_float() * SIZE[m.get_string(2)] / maxf(m.get_string(3).to_float() * SIZE[m.get_string(4)], 1.0), 0.0, 0.99)


func _why() -> String:
	return "It could not be downloaded, or Windows was not allowed to install it. Check the internet connection and try again."


func cancel() -> void:
	if _pid > 0:
		WindowsEmulators.close(_pid, true)
	if id != "":
		_stop()
