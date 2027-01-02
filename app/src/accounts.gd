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
		"fields": [["address", "Address"], ["token", "Key"]], "asks": [["address", "Address of your server"]], "more": ["token_id", "saves", "send", "device_id"],
	},
}

static var _file: ConfigFile
static var _is_unread := false


static func read(service: String, field: String) -> String:
	_load()
	return str(_file.get_value(service, field, ""))


## The file is there, but something held it when Uchii began. So nobody knows
## which accounts there are, and what belongs to one has to stay.
static func is_unread() -> bool:
	_load()
	return _is_unread


static func has(service: String) -> bool:
	for f: Array in SERVICES[service].fields:
		if read(service, f[0]) == "":
			return false
	return true


static func write(service: String, values: Dictionary) -> void:
	_load()
	# Nobody has said yet what is wrong with this one.
	_file.set_value(service, "refused", null)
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


## All of these at once. False when that could not be written: then they are all
## still there, here and in the file.
static func forget_all(services: Array) -> bool:
	_load()
	if not FileAccess.file_exists(FILE) and not FileAccess.file_exists(FILE + SafeFile.PART):
		return true
	var was := _file.encode_to_text()
	var next := ConfigFile.new()
	next.parse(was)
	for service: String in services:
		if next.has_section(service):
			next.erase_section(service)
	if not SafeFile.write_text(FILE, next.encode_to_text(), true):
		SafeFile.put_back(FILE, was)
		return false
	_file = next
	return true


## Changes one of `more`, and leaves the rest.
static func note(service: String, field: String, value: String) -> void:
	_load()
	_file.set_value(service, field, value.left(200))
	_save()


## A name for this copy of Uchii that says nothing about the computer: made up
## once, so that a server knows it again.
static func device() -> String:
	_load()
	if str(_file.get_value("uchii", "device", "")) == "":
		_file.set_value("uchii", "device", Crypto.new().generate_random_bytes(16).hex_encode())
		_save()
	return _file.get_value("uchii", "device")


## Notes that the service took the key, or did not. True when that is news. It
## is kept, so that each start does not tell it again.
static func refuse(service: String, on: bool) -> bool:
	if is_refused(service) == on or (on and not has(service)):
		return false
	_file.set_value(service, "refused", true if on else null)
	_save()
	return true


static func is_refused(service: String) -> bool:
	_load()
	return _file.get_value(service, "refused", false) == true and has(service)


static func _load() -> void:
	if _file == null:
		_file = ConfigFile.new()
		var all: Variant = SafeFile.read(FILE)
		_is_unread = all == null
		_file.parse(all if all != null else "")


static func _save() -> void:
	SafeFile.write_text(FILE, _file.encode_to_text(), true)
