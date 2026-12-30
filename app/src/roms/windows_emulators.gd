class_name WindowsEmulators
## Where emulators are on Windows, and where they keep the player's settings.
## The usual folder names follow ES-DE's es_find_rules.xml (MIT, see
## packaging/ES-DE-MIT.txt). Where winget puts them was looked up on Windows 11.

## `winget`: its name there, or "" when it has none that works: the one for
## Dolphin is an old version whose download is gone. `folders`: what its folder
## is usually called. `settings`: the file that tells it was used before, from
## the player's documents, their app data, or beside the program.
## Only those with `ours` can be told to use another folder than their own.
const ALL := {
	"retroarch": {"winget": "Libretro.RetroArch", "exes": ["retroarch.exe"], "folders": ["RetroArch-Win64", "RetroArch"], "ours": true,
		"settings": ["{beside}/retroarch.cfg"]},
	"ppsspp": {"winget": "PPSSPPTeam.PPSSPP", "exes": ["PPSSPPWindows64.exe"], "folders": ["PPSSPP"], "ours": true,
		"settings": ["{documents}/PPSSPP/PSP/SYSTEM/ppsspp.ini", "{beside}/memstick/PSP/SYSTEM/ppsspp.ini"]},
	"pcsx2": {"winget": "PCSX2Team.PCSX2", "exes": ["pcsx2-qt.exe"], "folders": ["PCSX2", "PCSX2-Qt"], "ours": true,
		"settings": ["{documents}/PCSX2/inis/PCSX2.ini", "{beside}/inis/PCSX2.ini"]},
	"dolphin": {"winget": "", "exes": ["Dolphin.exe"], "folders": ["Dolphin-x64", "Dolphin"], "ours": true,
		"settings": ["{appdata}/Dolphin Emulator/Config/Dolphin.ini", "{documents}/Dolphin Emulator/Config/Dolphin.ini", "{beside}/User/Config/Dolphin.ini"]},
	"azahar": {"winget": "AzaharEmu.Azahar", "exes": ["azahar.exe"], "folders": ["Azahar"], "ours": false, "settings": []},
	"cemu": {"winget": "Cemu.Cemu", "exes": ["Cemu.exe"], "folders": ["Cemu"], "ours": false, "settings": []},
	"melonds": {"winget": "melonDS.melonDS", "exes": ["melonDS.exe"], "folders": ["melonDS"], "ours": false, "settings": []},
}


static func is_here() -> bool:
	return OS.get_name() == "Windows"


## A folder Windows names in the environment, with "/" like Godot's paths.
static func named(variable: String) -> String:
	return OS.get_environment(variable).replace("\\", "/").trim_suffix("/")


## Folders that hold a folder for each program.
static func bases() -> Array[String]:
	var out: Array[String] = []
	for variable: String in ["ProgramFiles", "ProgramFiles(x86)"]:
		if named(variable) != "":
			out.append(named(variable))
	out.append(named("LOCALAPPDATA") + "/Programs")
	for own: String in ["", "/Emulators", "/Emulation/tools"]:
		out.append(named("USERPROFILE") + own)
	for i in DirAccess.get_drive_count():
		var drive := DirAccess.get_drive_name(i).trim_suffix("/")
		out.append_array([drive + "/", drive + "/Emulators"])
	return out


static func packages() -> String:
	return named("LOCALAPPDATA") + "/Microsoft/WinGet/Packages"


## The program, or "".
static func find(id: String, in_bases := bases(), in_packages := packages()) -> String:
	for base in in_bases:
		for folder: String in ALL[id].folders:
			var at := _in(base.path_join(folder), ALL[id].exes)
			if at != "":
				return at
	if ALL[id].winget == "" or not DirAccess.dir_exists_absolute(in_packages):
		return ""
	# Programs without an installer are unpacked here, some in a folder of
	# their own. winget's links to them elsewhere would not find their files.
	for folder in DirAccess.get_directories_at(in_packages):
		if not folder.begins_with(ALL[id].winget + "_"):
			continue
		var whole := in_packages.path_join(folder)
		for dir: String in [whole] + Array(DirAccess.get_directories_at(whole)).map(func(d: String) -> String: return whole.path_join(d)):
			var at := _in(dir, ALL[id].exes)
			if at != "":
				return at
	return ""


static func _in(dir: String, exes: Array) -> String:
	for exe: String in exes:
		if FileAccess.file_exists(dir.path_join(exe)):
			return dir.path_join(exe)
	return ""


## Whether the player used it before Uchii did.
static func has_settings(id: String) -> bool:
	var beside := find(id).get_base_dir()
	return ALL[id].settings.any(func(f: String) -> bool:
		return FileAccess.file_exists(f.format({"beside": beside, "appdata": named("APPDATA"), "documents": OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS).replace("\\", "/")})))


# ---- ending


## Whether this process is that emulator. Windows gives a number to another
## program soon after.
static func runs(id: String, pid: int) -> bool:
	var out := []
	if not ALL.has(id) or OS.execute("tasklist", ["/NH", "/FO", "CSV", "/FI", "PID eq %d" % pid], out) != 0:
		return false
	return ALL[id].exes.any(func(exe: String) -> bool: return "".join(out).to_lower().contains('"%s"' % exe.to_lower()))


## Asks a program to close as its X would, or ends it at once.
static func close(pid: int, by_force := false) -> void:
	OS.execute("taskkill", PackedStringArray(["/PID", str(pid), "/T"] + (["/F"] if by_force else [])))


# ---- links


## Makes the folder `at` lead to the folder `to`. A real link needs a right
## that players do not have; a junction does the same for folders without it.
static func lead(at: String, to: String) -> bool:
	var quoted := func(path: String) -> String: return "'" + path.replace("/", "\\").replace("'", "''") + "'"
	return OS.execute("powershell", ["-NoProfile", "-NonInteractive", "-Command", "New-Item -ItemType Junction -Path %s -Value %s -ErrorAction Stop | Out-Null" % [quoted.call(at), quoted.call(to)]]) == 0
