class_name Accounts
## Keys for the services Uchii can use. They stay in a file only this user can
## read, are sent to their own service and nowhere else, and are never logged.
##
## `fields`: what has to be there. `asks`: what the player enters on the phone,
## when that is not all of it. `more`: what else is kept, if there is any.

const FILE := "user://accounts.cfg"
const SERVICES := {
	"steamgriddb": {
		"name": "SteamGridDB", "icon": "image", "for": "Covers, banners and logos",
		"where": "https://www.steamgriddb.com/profile/preferences/api", "fields": [["key", "API key"]],
	},
	"retro": {
		"name": "RetroAchievements", "icon": "medal", "for": "Your points and progress",
		"where": "https://retroachievements.org/settings", "fields": [["user", "User name"], ["key", "Web API key"]],
	},
	# No key to paste: RommPair gets one from the player's own server.
	"romm": {
		"name": "RomM", "icon": "cloud", "for": "Games from your own server", "where": "",
		"fields": [["address", "Address"], ["token", "Key"]], "asks": [["address", "Address of your server"]], "more": ["token_id"],
	},
}

static var _file: ConfigFile


static func read(service: String, field: String) -> String:
	_load()
	return str(_file.get_value(service, field, ""))


static func has(service: String) -> bool:
	for f: Array in SERVICES[service].fields:
		if read(service, f[0]) == "":
			return false
	return true


static func write(service: String, values: Dictionary) -> void:
	_load()
	for f: Array in SERVICES[service].fields:
		_file.set_value(service, f[0], str(values.get(f[0], "")).strip_edges().left(200))
	for f: String in SERVICES[service].get("more", []):
		_file.set_value(service, f, str(values.get(f, "")).strip_edges().left(200))
	_save()


## What the player enters on the phone, `[id, name]` each.
static func asks(service: String) -> Array:
	return SERVICES[service].get("asks", SERVICES[service].fields)


static func forget(service: String) -> void:
	_load()
	if _file.has_section(service):
		_file.erase_section(service)
	_save()


## A name for this copy of Uchii that says nothing about the computer: made up
## once, so that a server knows it again.
static func device() -> String:
	_load()
	if str(_file.get_value("uchii", "device", "")) == "":
		_file.set_value("uchii", "device", Crypto.new().generate_random_bytes(16).hex_encode())
		_save()
	return _file.get_value("uchii", "device")


static func _load() -> void:
	if _file == null:
		_file = ConfigFile.new()
		_file.load(FILE)


static func _save() -> void:
	# Closed to others before anything is in it.
	if not FileAccess.file_exists(FILE):
		FileAccess.open(FILE, FileAccess.WRITE).close()
	if OS.get_name() != "Windows":
		FileAccess.set_unix_permissions(FILE, FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER)
	_file.save(FILE)
