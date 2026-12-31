class_name AchievementLogin
## Whether an emulator is signed in to RetroAchievements, and how the player
## does that in it. Uchii only looks whether a name and a token are there. It
## never keeps, shows or writes one.

## Where the name and the token are: `[file, section, key]`. A file without a
## key holds nothing but the token.
const NAME := {
	"retroarch": ["/config/retroarch/retroarch.cfg", "", "cheevos_username"], "pcsx2": ["/data/PCSX2/inis/PCSX2.ini", "Achievements", "Username"],
	"ppsspp": ["/memstick/PSP/SYSTEM/ppsspp.ini", "Achievements", "AchievementsUserName"], "dolphin": ["/user/Config/RetroAchievements.ini", "Achievements", "Username"],
}
## PCSX2 had it with the other settings before 2.8. RetroArch has the password
## until it was used once.
const TOKEN := {
	"retroarch": [["/config/retroarch/retroarch.cfg", "", "cheevos_token"], ["/config/retroarch/retroarch.cfg", "", "cheevos_password"]],
	"pcsx2": [["/data/PCSX2/inis/secrets.ini", "Achievements", "Token"], ["/data/PCSX2/inis/PCSX2.ini", "Achievements", "Token"]],
	"ppsspp": [["/memstick/PSP/SYSTEM/ppsspp_retroachievements.dat"]],
	"dolphin": [["/user/Config/RetroAchievements.ini", "Achievements", "ApiToken"]],
}
## `[key, its value when nobody chose]`, beside the name.
const ENABLED := {"retroarch": ["cheevos_enable", false], "pcsx2": ["Enabled", false], "ppsspp": ["AchievementsEnable", false], "dolphin": ["Enabled", false]}
const HARDCORE := {"retroarch": ["cheevos_hardcore_mode_enable", true], "pcsx2": ["ChallengeMode", false], "ppsspp": ["AchievementsChallengeMode", true], "dolphin": ["HardcoreEnabled", true]}
## Where hardcore mode is turned off: the same page as in the steps.
const PLACE := {"retroarch": "Settings, then Achievements", "pcsx2": "Settings, then Achievements", "ppsspp": "Settings, then Tools, then RetroAchievements", "dolphin": "Tools, then Achievements"}

const TERMINAL := "This line does it, in a terminal:"
## PowerShell takes a line that begins with a quoted path for a text.
const RUN_BOX := "Press Windows + R and put in this line:"
const KEYBOARD := "In Game Mode, hold the Steam button and press X for a keyboard."
const STEPS := {
	"retroarch": "1. Start any game that runs in RetroArch.
2. Open Uchii's quick settings over it and choose “RetroArch menu”. Pressing both sticks in opens it too.
3. Go back once, to the main menu, and open Settings, then Achievements.
4. Turn on Achievements. More rows appear below it.
5. Choose Username, then Password. RetroArch shows a keyboard for the controller.
6. Close the game and start it again. RetroArch signs in when a game starts.",
	"pcsx2": "1. Start any PlayStation 2 game.
2. Open Uchii's quick settings over it and choose “PCSX2 menu”. On a keyboard that is Esc.
3. Choose Settings, near the bottom. Press right until you are at Achievements.
4. Choose Login. Choose the first field and put in your name, then the second one for your password. PCSX2 has no keyboard for the controller. " + KEYBOARD + "
5. Choose Login below them. When it says that you are logged in, go left to Dismiss.
6. Say yes when it asks whether to turn on achievements. It asks about hardcore mode too.",
	"ppsspp": "1. Start any PSP game.
2. Open Uchii's quick settings over it and choose “PPSSPP menu”. LT opens it too.
3. Choose Settings, then Tools, then RetroAchievements.
4. Turn on “Achievements enabled”.
5. Choose Username, then Password. The keyboard sign beside the text shows one for the controller.
6. Choose Log in. On Windows there is only this row, and it asks for both in a small window.",
	"dolphin": "Dolphin has no menu for the controller while a game runs. This needs a mouse or a touch screen, and a keyboard, on the desktop.

1. Close every game that runs in Dolphin.
2. Open Dolphin with Uchii's settings. Opened the usual way it has other settings. {where}

%s

3. In the menu at the top choose Tools, then Achievements.
4. Turn on “Enable RetroAchievements.org Integration”.
5. Put in your name and password, and choose Log In.",
}


static func _has(dir: String, at: Array) -> bool:
	if at.size() == 1:
		return SafeFile.is_there(dir + at[0])
	var v: Variant = EmulatorFiles.read(dir + at[0], at[1], at[2])
	return v != null and str(v).trim_prefix("\"").trim_suffix("\"") != ""


static func _is(id: String, dir: String, what: Array) -> bool:
	return AchievementPopups.is_on(EmulatorFiles.read(dir + NAME[id][0], NAME[id][1], what[0]), what[1])


## `{ in, on, hardcore }`: signed in, achievements are on, and whether it plays
## in hardcore mode then. Reads files: for a worker.
static func look(id: String, dir: String) -> Dictionary:
	var on := _is(id, dir, ENABLED[id])
	return {"in": _has(dir, NAME[id]) and TOKEN[id].any(func(at: Array) -> bool: return _has(dir, at)), "on": on, "hardcore": on and _is(id, dir, HARDCORE[id])}


## What hardcore mode takes away here, in one line.
static func hardcore_words(id: String) -> String:
	return "Hardcore mode is on: “Save and close” cannot take you back" if id in ["retroarch", "pcsx2"] else "Hardcore mode is on: no saved state can be loaded"


## The page behind its row. `facts` as from `look`, `installed` as from
## Emulators.find.
static func page(id: String, facts: Dictionary, installed: Dictionary) -> String:
	var name_ := Emulators.name_of(id)
	var out := "%s is signed in to RetroAchievements." % name_ if facts.in else "%s is not signed in to RetroAchievements yet. You do that once, in %s itself. Uchii never asks for your password." % [name_, name_]
	if facts.in and not facts.on:
		out += " But achievements are turned off in it, so nothing is unlocked. The way to turn them on is below."
	if facts.hardcore:
		out += "\n\nHardcore mode is on. In it %s can load no saved state%s. That is a rule of RetroAchievements. You can turn it off in %s under %s. Achievements still count then, but not as hardcore ones. Uchii never changes this for you." % [name_, ", so “Save and close” cannot take you back to your place" if id in ["retroarch", "pcsx2"] else "", name_, PLACE[id]]
	elif HARDCORE[id][1]:
		out += "\n\n%s turns on hardcore mode together with achievements. In it no saved state can be loaded%s. If you want to use saved states, turn off hardcore mode under %s." % [name_, ", so “Save and close” cannot take you back to your place" if id == "retroarch" else "", PLACE[id]]
	return out + "\n\n%s\n\n%s" % ["How to change it" if facts.in else "How to sign in", STEPS[id].replace("%s", _dolphin_line(installed)).replace("{where}", RUN_BOX if WindowsEmulators.is_here() else TERMINAL)]


## Starts Dolphin's own window with the settings that Uchii gives it.
static func _dolphin_line(installed: Dictionary) -> String:
	var dir := ProjectSettings.globalize_path("user://emulators/dolphin")
	var how: Dictionary = installed.get("dolphin", {"kind": "flatpak", "at": "org.DolphinEmu.dolphin-emu"})
	if how.kind == "flatpak":
		return "flatpak run --filesystem=\"%s\" --filesystem=\"%s\" %s -u \"%s/user\"" % [dir, ProjectSettings.globalize_path("user://saves"), how.at, dir]
	return "\"%s\" -u \"%s/user\"" % ([how.at.replace("/", "\\"), dir.replace("/", "\\")] if WindowsEmulators.is_here() else [how.at, dir])
