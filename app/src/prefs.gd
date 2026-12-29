class_name Prefs
## What the player chose, kept in one file.

const FILE := "user://settings.cfg"
const DEFAULTS := {
	"look/theme": "pocket",
	"theme_pocket/mode": "auto",
	## A name from Themes.ACCENTS, or "custom" for the colour below.
	"theme_pocket/accent": "pool blue",
	"theme_pocket/custom": "#8A5CD6",
	"sound/on": true,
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
	## The two buttons that open Steam's menus open ours while Uchii shows.
	"controls/own_menus": true,
	## In a game the right one opens our quick settings instead of Steam's.
	"controls/own_in_games": true,
	## Those two trade places with View and Menu, in games too.
	"controls/swap_legion": false,
	## Square covers from SteamGridDB, once there is a key for it.
	"art/covers": true,
	## Off: playing one takes about four times the processor of a still home screen.
	"art/trailers": false,
}

static var _file: ConfigFile


static func read(key: String) -> Variant:
	if _file == null:
		_file = ConfigFile.new()
		_file.load(FILE)
		# Light or dark was one setting for every theme before.
		if _file.has_section_key("look", "mode"):
			if not _file.has_section_key("theme_pocket", "mode"):
				_file.set_value("theme_pocket", "mode", _file.get_value("look", "mode"))
			_file.erase_section_key("look", "mode")
	var at := key.split("/")
	var usual: Variant = DEFAULTS[key]
	if not _file.has_section_key(at[0], at[1]):
		return usual
	var v: Variant = _file.get_value(at[0], at[1])
	return v if usual == null or typeof(v) == typeof(usual) else usual


static func write(key: String, value: Variant) -> void:
	read(key)
	var at := key.split("/")
	_file.set_value(at[0], at[1], value)
	_file.save(FILE)


static func flip(key: String) -> void:
	write(key, not read(key))
