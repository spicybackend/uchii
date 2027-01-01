class_name SetupStart
## Whether the first setup shows at this start, and at which step. Only a new
## player gets it by itself. Who has used Uchii before never does.

## The step the player is at, "" when no setup is going on.
const STEP := "setup/step"
## How many games there were when the last one ended, below 0 before that.
const GAMES := "setup/games"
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


## No settings, and that is certain: a file that is held, cannot be read or is
## only there under its other name belongs to somebody. So does a folder where
## Uchii ran before, as of a player who never had a game or chose anything.
static func is_new(file := Prefs.FILE, ran := Problems.NOTE) -> bool:
	for path: String in [file, file + SafeFile.PART, ran]:
		if FileAccess.file_exists(path):
			return false
	var d := DirAccess.open(file.get_base_dir())
	if d == null or d.list_dir_begin() != OK:
		return false
	d.list_dir_end()
	var all: Variant = SafeFile.read(file)
	return all is String and all == ""


## From here on the next start goes on at `step`.
static func note(step: String) -> void:
	if Prefs.read(STEP) != step:
		Prefs.write(STEP, step)


## What is different for a new player from the defaults. After the first page, as
## Windows takes a moment to say it, see SystemClock.
static func first_choices() -> void:
	if SystemClock.is_24():
		Prefs.write(SystemStatus.PREF, true)


## The setup is over. The empty step stays in the file, so that the next start
## knows this player. `games` is below 0 when nobody can tell yet.
static func over(games: int) -> void:
	Prefs.write(STEP, "")
	Prefs.write(GAMES, games)
