class_name Emulators
## The emulators Uchii can start, where they are installed, and which one a
## game uses. Names of programs and files follow ES-DE's es_find_rules.xml
## (MIT, see packaging/ES-DE-MIT.txt).
##
## A "choice" is one way to start a game: an emulator's id, "ra:" and a core of
## RetroArch, or "own-" and a number for one the player added.

const ALL := {
	"retroarch": {"name": "RetroArch", "flatpak": "org.libretro.RetroArch", "programs": ["retroarch"], "images": ["RetroArch-Linux*.AppImage"],
		"settings": "retroarch/retroarch.cfg", "about": "Most older systems, and PlayStation"},
	"ppsspp": {"name": "PPSSPP", "flatpak": "org.ppsspp.PPSSPP", "programs": ["ppsspp", "PPSSPPSDL", "PPSSPPQt"], "images": ["PPSSPP*.AppImage"],
		"settings": "ppsspp/PSP/SYSTEM/ppsspp.ini", "about": "PlayStation Portable"},
	"pcsx2": {"name": "PCSX2", "flatpak": "net.pcsx2.PCSX2", "programs": ["pcsx2-qt", "pcsx2"], "images": ["pcsx2-*.AppImage"],
		"settings": "PCSX2/inis/PCSX2.ini", "about": "PlayStation 2"},
	"dolphin": {"name": "Dolphin", "flatpak": "org.DolphinEmu.dolphin-emu", "programs": ["dolphin-emu"], "images": ["Dolphin_Emulator*.AppImage"],
		"settings": "dolphin-emu/Dolphin.ini", "about": "GameCube and Wii"},
	"azahar": {"name": "Azahar", "flatpak": "org.azahar_emu.Azahar", "programs": ["azahar"], "images": ["azahar*.AppImage"],
		"settings": "azahar-emu/qt-config.ini", "about": "Nintendo 3DS"},
	"cemu": {"name": "Cemu", "flatpak": "info.cemu.Cemu", "programs": ["cemu", "Cemu"], "images": ["Cemu*.AppImage", "Cemu/Cemu"],
		"settings": "Cemu/settings.xml", "about": "Wii U"},
	"melonds": {"name": "melonDS", "flatpak": "net.kuribo64.melonDS", "programs": ["melonDS", "melonds"], "images": ["melonDS*.AppImage"],
		"settings": "melonDS/melonDS.toml", "about": "Nintendo DS"},
}
const IMAGE_FOLDERS: Array[String] = ["Applications", "AppImages", ".local/share/applications", ".local/bin", "bin"]
const CORES := {
	"mesen": "Mesen", "nestopia": "Nestopia", "fceumm": "FCEUmm", "snes9x": "Snes9x", "bsnes": "bsnes", "mupen64plus_next": "Mupen64Plus-Next", "parallel_n64": "ParaLLEl N64",
	"gambatte": "Gambatte", "sameboy": "SameBoy", "mgba": "mGBA", "gpsp": "gpSP", "melondsds": "melonDS DS", "mednafen_psx_hw": "Beetle PSX HW", "mednafen_psx": "Beetle PSX", "pcsx_rearmed": "PCSX ReARMed",
	"genesis_plus_gx": "Genesis Plus GX", "picodrive": "PicoDrive", "blastem": "BlastEm", "mednafen_saturn": "Beetle Saturn", "yabasanshiro": "YabaSanshiro", "flycast": "Flycast",
	"azahar": "Azahar", "fbneo": "FinalBurn Neo", "geolith": "Geolith", "mame": "MAME", "mame2003_plus": "MAME 2003-Plus",
}

## What is here, as the tests want it. Null: look for it.
static var stand_in: Variant = null


static func program_of(choice: String) -> String:
	return "retroarch" if choice.begins_with("ra:") else choice


static func name_of(choice: String) -> String:
	if choice.begins_with("ra:"):
		return "RetroArch, " + CORES.get(choice.trim_prefix("ra:"), choice.trim_prefix("ra:"))
	if ALL.has(choice):
		return ALL[choice].name
	return OwnEmulators.of(choice).get("name", "")


## Every way to start games of a system, the ones the player added first.
static func choices(system: String) -> Array[String]:
	var out := OwnEmulators.for_system(system)
	out.append_array(RomSystems.ALL[system].run)
	return out


## `{ id: { kind, at } }` of all that are here. `kind` is "flatpak",
## "program" or "image", `at` its id or path.
static func find() -> Dictionary:
	if stand_in is Dictionary:
		return stand_in.duplicate()
	var out := {}
	for id: String in ALL:
		var at := WindowsEmulators.find(id) if WindowsEmulators.is_here() else _program(ALL[id])
		if at != "":
			out[id] = {"kind": "program", "at": at}
			continue
		if WindowsEmulators.is_here():
			continue
		at = _image(ALL[id])
		if at != "":
			out[id] = {"kind": "image", "at": at}
		elif has_flatpak(ALL[id].flatpak):
			out[id] = {"kind": "flatpak", "at": ALL[id].flatpak}
	for own in OwnEmulators.all():
		if has_flatpak(own.at) if own.kind == "flatpak" else FileAccess.file_exists(own.at):
			out[own.id] = {"kind": own.kind, "at": own.at}
	return out


static func _program(about: Dictionary) -> String:
	for dir in OS.get_environment("PATH").split(":", false):
		# Flatpak puts small scripts in these; the app itself is found below.
		if dir.ends_with("flatpak/exports/bin"):
			continue
		for name: String in about.programs:
			if FileAccess.file_exists(dir + "/" + name):
				return dir + "/" + name
	return ""


static func _image(about: Dictionary) -> String:
	var home := OS.get_environment("HOME")
	for folder in IMAGE_FOLDERS:
		for pattern: String in about.images:
			var dir := (home + "/" + folder + "/" + pattern).get_base_dir()
			for file in DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray():
				if file.matchn(pattern.get_file()):
					return dir + "/" + file
	return ""


static func flatpak_folders() -> Array[String]:
	var own := OS.get_environment("FLATPAK_USER_DIR")
	return [own if own != "" else OS.get_environment("HOME") + "/.local/share/flatpak", "/var/lib/flatpak"]


static func has_flatpak(id: String) -> bool:
	return Game.safe_id(id) and flatpak_folders().any(func(dir: String) -> bool: return DirAccess.dir_exists_absolute(dir + "/app/" + id + "/current/active"))


# ---- what the player chose


## What the program that installs it calls it: Flatpak, or winget on Windows.
## "" when the player has to install it.
static func package(id: String) -> String:
	if not ALL.has(id):
		return ""
	return WindowsEmulators.ALL[id].winget if WindowsEmulators.is_here() else ALL[id].flatpak


## The name of the emulator with this package.
static func of_package(what: String) -> String:
	return ALL.get(id_of_package(what), {"name": what}).name


static func id_of_package(what: String) -> String:
	for id: String in ALL:
		if package(id) == what:
			return id
	return ""


## Whether `id` starts with Uchii's settings. Someone who used it before has
## settings and saves of their own, and keeps those until they choose.
static func uses_ours(id: String) -> bool:
	if not can_use_ours(id):
		return false
	var chosen: Variant = Prefs.read("emulators/settings").get(id)
	return chosen == "ours" if chosen in ["ours", "own"] else not has_settings(id)


## Some always use the same folder on Windows. Those start as they were set up.
static func can_use_ours(id: String) -> bool:
	return ALL.has(id) and (not WindowsEmulators.is_here() or WindowsEmulators.ALL[id].ours)


static func use_ours(id: String, on: bool) -> void:
	var all: Dictionary = Prefs.read("emulators/settings").duplicate()
	all[id] = "ours" if on else "own"
	Prefs.write("emulators/settings", all)


static func has_settings(id: String) -> bool:
	if WindowsEmulators.is_here():
		return WindowsEmulators.has_settings(id)
	return FileAccess.file_exists(own_folder(id, "config").path_join(ALL[id].settings))


## Where an emulator keeps the player's own settings ("config") or data.
static func own_folder(id: String, what: String) -> String:
	var home := OS.get_environment("HOME")
	var box: String = home + "/.var/app/" + ALL[id].flatpak + "/" + what
	if DirAccess.dir_exists_absolute(box) and _program(ALL[id]) == "":
		return box
	return home + ("/.config" if what == "config" else "/.local/share")


## How to start `g`: what was chosen for it, then for its system, then the
## first that is here. "" when there is none.
static func choice_for(g: Game, installed: Dictionary) -> String:
	var all := choices(g.system)
	var for_game: Variant = Prefs.read("emulators/for_game").get(g.key())
	var for_system: Variant = Prefs.read("emulators/for_system").get(g.system)
	for want: Variant in [for_game, for_system] + all:
		if want is String and want in all and installed.has(program_of(want)):
			return want
	return ""


## "" goes back to the usual one.
static func choose(where: String, key: String, choice: String) -> void:
	var all: Dictionary = Prefs.read("emulators/" + where).duplicate()
	if choice == "":
		all.erase(key)
	else:
		all[key] = choice
	Prefs.write("emulators/" + where, all)
