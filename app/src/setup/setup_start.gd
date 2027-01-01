class_name SetupStart
## Whether the first setup shows at this start, and at which step. Only a new
## player gets it by itself. Who has used Uchii before never does.

## The step the player is at, "" when no setup is going on.
const STEP := "setup/step"
## How many games there were when the last one ended, below 0 before that.
const GAMES := "setup/games"
## What is there before the player ever saw Uchii, on Linux and on Windows: the
## logs and the shaders of Godot, and what install.sh notes about the pictures it
## gives our shortcut in Steam.
const BY_ITSELF: Array[String] = ["logs", "shader_cache", "vulkan", "steam_art.txt"]
const STEPS: Array[String] = ["hello", "games", "emulators", "look", "buttons", "accounts", "ready"]
## Started like this Uchii is no home screen: the panel over a game, and what
## runs without a window.
const OTHERS: Array[String] = ["--panel", PanelWindow.OVER_GAME, "--with-game-mode", GamePause.WORD, "--steam-art"]


## The step to begin at, or "". Ask before anything writes a setting.
## UCHII_SETUP: "off" never shows it, "on" always does.
static func wanted(how := OS.get_environment("UCHII_SETUP"), words := OS.get_cmdline_user_args()) -> String:
	if how == "off" or OTHERS.any(func(word: String) -> bool: return word in words):
		return ""
	var at: String = Prefs.read(STEP)
	if at in STEPS:
		return at
	return STEPS[0] if how == "on" or is_new() else ""


## Only an empty folder is that of a new player. Whatever else is in it, also a
## file that is held or only there under its other name, belongs to somebody who
## used Uchii before.
static func is_new(dir := "user://") -> bool:
	var d := DirAccess.open(dir)
	if d == null:
		return false
	d.include_hidden = true
	if d.list_dir_begin() != OK:
		return false
	var name_ := d.get_next()
	while name_ != "":
		if name_ not in BY_ITSELF:
			return false
		name_ = d.get_next()
	return true


## From here on the next start goes on at `step`.
static func note(step: String) -> void:
	if Prefs.read(STEP) != step:
		Prefs.write(STEP, step)


## What is different for a new player from the defaults. After the first page, as
## Windows takes a moment to say it, see SystemClock.
static func first_choices() -> void:
	# Once: after that it is the player's, also when they go back to Hello.
	if not Prefs.has(SystemStatus.PREF) and SystemClock.is_24():
		Prefs.write(SystemStatus.PREF, true)


## The setup is over. The empty step stays in the file, so that the next start
## knows this player. `games` is below 0 when nobody can tell yet.
static func over(games: int) -> void:
	Prefs.write(STEP, "")
	Prefs.write(GAMES, games)
