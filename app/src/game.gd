class_name Game
extends RefCounted
## One installed game, whatever store it came from.

const MONTHS: Array[String] = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]

var id := ""
var store := ""
var title := ""
var minutes := 0
## Unix time, 0 when never played.
var last_played := 0
## Unix time, 0 when not known.
var installed := 0
## Where it is installed, "" when not known.
var folder := ""
var needs_update := false
## Local picture files, empty when there is none.
var hero := ""
var cover := ""
var logo := ""
## A square cover, used as it is instead of a tile made from the others.
var square := ""
## Achievements in all and unlocked, 0 when the store keeps none here.
var achievements := 0
var unlocked := 0
## The folder of the Steam account these came from.
var steam_user := ""
## Where to fetch the pictures that are not here: "hero", "cover", "logo".
var art_urls := {}
## How the program that starts it was installed: "native" or "flatpak".
var via := "native"
## Epic's own launcher has it and starts it, not Heroic. The key is the same
## for both, so a game keeps its place when it moves from one to the other.
var by_epic := false
## Only then: what that launcher asks for besides the id, "" when not known.
var epic_space := ""
var epic_item := ""
## Only for the Xbox app: which program in its package to start.
var xbox_app := ""
## Only for ROMs: the system, see RomSystems, and the file to start.
var system := ""
var path := ""
## Only for a system's own tile: how many games it has here, and how many more
## are only on the player's RomM server.
var count := 0
var away := 0


## Ids become part of links and file names, so nothing else gets through.
static func safe_id(text: String) -> bool:
	return RegEx.create_from_string("^[A-Za-z0-9_-][A-Za-z0-9._-]{0,99}\\z").search(text) != null


## Without the marks that make a small label harder to read.
func plain_title() -> String:
	return title.replace("\u00ae", "").replace("\u2122", "")


func store_name() -> String:
	if store in ["rom", "romm", "system"]:
		return RomSystems.name_of(system)
	return {"steam": "Steam", "epic": "Epic", "xbox": "Xbox"}.get(store, store)


## The program that starts it.
func starts_in() -> String:
	return "Xbox" if store == "xbox" else "Epic Games" if by_epic else "Heroic" if by_heroic() else "Steam"


## Its store does not say here how long it was played, so Uchii counts. Such
## a store can also show itself first, before the game comes.
func is_counted() -> bool:
	return by_epic or store == "xbox"


func by_heroic() -> bool:
	return store == "epic" and not by_epic


## A system on the home screen, which opens a page with its games.
func is_system() -> bool:
	return store == "system"


## The file it is, which tells games with the same title apart.
func file() -> String:
	return path


## How many games a system has.
func count_text() -> String:
	return away_text() if count == 0 and away > 0 else "1 game" if count == 1 else "%d games" % count


func away_text() -> String:
	return "%d on your server" % away


func key() -> String:
	return store + ":" + id


func playtime_text() -> String:
	if minutes <= 0:
		if is_counted() and last_played <= 0:
			return "Not played here yet"
		return "Not played yet" if last_played <= 0 else "Under a minute played"
	if minutes < 60:
		return "%d min played" % minutes
	var hours := minutes / 60.0
	return ("%.1f h played" % hours if hours < 10.0 else "%d h played" % int(hours)).replace(".0 h", " h")


func last_played_text(now: int, utc_offset_minutes: int) -> String:
	if last_played <= 0:
		return ""
	var shift := utc_offset_minutes * 60
	@warning_ignore("integer_division")
	var days := (now + shift) / 86400 - (last_played + shift) / 86400
	if days <= 0:
		return "Played today"
	if days == 1:
		return "Played yesterday"
	if days < 7:
		return "Played %d days ago" % days
	var d := Time.get_datetime_dict_from_unix_time(last_played + shift)
	return "Played %d %s %d" % [d.day, MONTHS[d.month - 1], d.year]
