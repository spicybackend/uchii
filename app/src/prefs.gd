class_name Prefs
## What the player chose, kept in one file.

const FILE := "user://settings.cfg"
const DEFAULTS := {
	## The step of the first setup the player is at, and how many games there were
	## after the last one, see SetupStart.
	"setup/step": "",
	"setup/games": -1,
	"look/theme": "pocket",
	"theme_pocket/mode": "auto",
	## A name from Themes.ACCENTS, or "custom" for the colour below.
	"theme_pocket/accent": "pool blue",
	"theme_pocket/custom": "#8A5CD6",
	"sound/on": true,
	## The time as 19:30 instead of 7:30 pm.
	"look/clock_24": false,
	## When it gets dark and light by itself, in minutes, see DayTimes.
	"look/dark_from": 19 * 60,
	"look/light_from": 7 * 60,
	## Where games are not shown from, see GameLibrary.SOURCES.
	"games/hidden": [],
	## How often Uchii asks for a newer version by itself, see NewVersion.
	"updates/every": "off",
	## Send a report by itself when Uchii breaks: "on", "off", or "ask" until the
	## player has said which.
	"reports/auto": "ask",
	## Which messages the status pill says, by kind, and the ring for what Uchii
	## does by itself, see MessageKinds.
	"messages/games": "all",
	"messages/covers": "all",
	"messages/downloads": "all",
	"messages/saves": "all",
	"messages/emulators": "all",
	"messages/achievements": "all",
	"messages/version": "all",
	"messages/ring": true,
	## What emulators show over a game about achievements, see AchievementPopups.
	"achievements/unlocked": "as_it_is",
	"achievements/progress": "as_it_is",
	"achievements/leaderboards": "as_it_is",
	"achievements/sound": "as_it_is",
	"home/rows": 2,
	"home/widgets": null,
	## See HomePlaces.
	"home/places": null,
	## One of GameSort.ALL, or "own" for where the player put each game.
	"home/sort": "own",
	"home/sort_flipped": false,
	## The game started from here last, `{key, at}`: Steam notes it late.
	"home/last_started": null,
	## The right face button confirms and the bottom one goes back.
	"controls/swap_confirm": false,
	## Whose names and signs the buttons have, see ButtonIcons.
	"controls/icons": "auto",
	"controls/icons_colour": false,
	## The button that opens the quick settings: on the handheld, on controllers
	## without a choice of their own, and on those with one. See UchiiButton.
	## "" is the usual one of this handheld.
	"controls/uchii_button": "",
	"controls/uchii_button_others": "both",
	"controls/uchii_button_pads": {},
	## The buttons that make an emulated game run fast, see SpeedUp. The one to
	## hold is the Uchii button.
	"controls/fast_how": "hold",
	"controls/fast_button": "rt",
	## The ones for saving and loading a state go with the same button, see
	## Shortcuts. One of SpeedUp.BUTTONS, "off", or "usual".
	"controls/save_button": "usual",
	"controls/load_button": "usual",
	## How fast that is, one of FastSpeed.ALL. 0 is as fast as it goes.
	"controls/fast_speed": 0.0,
	## The controller a Wii game gets, for all, for one by its key, and the
	## buttons the player changed, see WiiControls.
	"wii/controller": "",
	"wii/for_game": {},
	"wii/buttons": {},
	## Square covers from SteamGridDB, once there is a key for it.
	"art/covers": true,
	## `{ key of a game: [number, name] }`: its page on SteamGridDB, where the
	## player searched for that.
	"art/matches": {},
	## Off: playing one takes about four times the processor of a still home screen.
	"art/trailers": false,
	## Folders the player added, and the ones found by itself but taken out.
	"roms/folders": [],
	"roms/left_out": [],
	"bios/folders": [],
	"bios/left_out": [],
	## `{ folder: system }` for folders whose files do not say, see RomScan.
	"roms/answers": {},
	## Fetch covers for ROM games from libretro.
	"roms/covers": true,
	## Systems whose page shows covers whole instead of square, see CoverShape.
	"roms/whole_covers": [],
	## Start a game at the state saved last, see RomResume. On, because "Save and
	## close" would seem to do nothing otherwise.
	"roms/resume": true,
	## An emulated game stands still under the quick settings, see GamePause.
	"roms/pause": false,
	## Keys of ROM games with a tile of their own.
	"roms/pinned": [],
	## Show the games of the RomM server that are not on this device.
	"romm/show": true,
	## Where its games go, one of the ROM folders. "" for the first there is.
	"romm/folder": "",
	## Keep saves on the RomM server, and save states with them, see RommSaves.
	## And the games it leaves out, by SaveNotes.id_of.
	"romm/saves": false,
	"romm/states": true,
	"romm/saves_left_out": [],
	## Games can be sent to the RomM server, see RommSend.
	"romm/send": false,
	## What waits for the player in Activity and was looked at there, by id.
	"activity/seen": [],
	## Emulators the player added, see OwnEmulators.
	"emulators/own": [],
	## `{ id: "ours" or "own" }`: with whose settings each one starts.
	"emulators/settings": {},
	## What starts one game, by its key, or a whole system, see Emulators.
	"emulators/for_game": {},
	"emulators/for_system": {},
	## The border around a game in RetroArch, by its key or its system, see
	## Borders.
	"borders/for_game": {},
	"borders/for_system": {},
	## What was chosen on the Display page, see DisplayChoice, and whether the
	## player was ever there, see DisplayKeys.
	"display/for_game": {},
	"display/for_system": {},
	"display/opened": false,
}

static var _file: ConfigFile
## Workers read settings too.
static var _lock := Mutex.new()


static func read(key: String) -> Variant:
	_lock.lock()
	var v: Variant = _read(key)
	_lock.unlock()
	return v


## Whether the player chose something, also when that is what it is anyway.
static func has(key: String) -> bool:
	_lock.lock()
	_read(key)
	var at := key.split("/")
	var out := _file.has_section_key(at[0], at[1])
	_lock.unlock()
	return out


static func _read(key: String) -> Variant:
	if _file == null:
		_file = ConfigFile.new()
		var all: Variant = SafeFile.read(FILE)
		_file.parse(all if all != null else "")
		# Light or dark was one setting for every theme before.
		if _file.has_section_key("look", "mode"):
			if not _file.has_section_key("theme_pocket", "mode"):
				_file.set_value("theme_pocket", "mode", _file.get_value("look", "mode"))
			_file.erase_section_key("look", "mode")
		_carry_buttons()
	var at := key.split("/")
	var usual: Variant = DEFAULTS[key]
	if not _file.has_section_key(at[0], at[1]):
		return usual
	var v: Variant = _file.get_value(at[0], at[1])
	return v if usual == null or typeof(v) == typeof(usual) else usual


## Older versions had six settings for what is one button now. They stay in the
## file, for a player who goes back to one of those.
static func _carry_buttons() -> void:
	if not _file.has_section("controls") or _file.has_section_key("controls", UchiiButton.CARRIED):
		return
	var old := {}
	for key in _file.get_section_keys("controls"):
		old[key] = _file.get_value("controls", key)
	_file.set_value("controls", UchiiButton.CARRIED, true)
	var now := UchiiButton.carried(old)
	for key: String in now:
		if key in UchiiButton.KEYS and old.has(key.get_slice("/", 1)):
			continue
		_file.set_value("controls", key.get_slice("/", 1), now[key])


static func write(key: String, value: Variant) -> void:
	_lock.lock()
	_read(key)
	var at := key.split("/")
	_file.set_value(at[0], at[1], value)
	_save()
	_lock.unlock()


## Takes the choice out, so that the default counts again, a later one too.
static func remove(key: String) -> void:
	_lock.lock()
	_read(key)
	var at := key.split("/")
	if _file.has_section_key(at[0], at[1]):
		_file.erase_section_key(at[0], at[1])
		_save()
	_lock.unlock()


## For SetupReset: takes out `away` and sets `to`, unless the reset with this `id`
## was done in here already. The id is in the file from then on, whoever writes
## it. False when it could not be written now.
static func reset(id: String, away: Array, to: Dictionary) -> bool:
	_lock.lock()
	_read(DEFAULTS.keys()[0])
	if _file.get_value("uchii", "reset", "") != id:
		for key: String in away:
			if _file.has_section_key(key.get_slice("/", 0), key.get_slice("/", 1)):
				_file.erase_section_key(key.get_slice("/", 0), key.get_slice("/", 1))
		for key: String in to:
			_file.set_value(key.get_slice("/", 0), key.get_slice("/", 1), to[key])
		_file.set_value("uchii", "reset", id)
	var good := _save()
	_lock.unlock()
	return good


static func _save() -> bool:
	if SetupReset.is_held:
		SafeFile.could_not(FILE)
		return false
	return SafeFile.write_text(FILE, _file.encode_to_text())


static func flip(key: String) -> void:
	write(key, not read(key))
