class_name Trouble
extends RefCounted
## What stops Uchii from the outside: a key that is refused, no internet, a full
## drive. Each is told once, however many pictures it is about.

## The key of a service was refused, or is good again.
signal changed

## What needs the player then, and why it matters.
const REFUSED := {
	"steamgriddb": ["SteamGridDB key not accepted", "Put in a new key to get covers again"],
	"retro": ["RetroAchievements key not accepted", "Put in a new key to update your points"],
	"romm": ["Your RomM server turned Uchii away", "Connect it again to see its games"],
}

var _activity: Activity
var _told_offline := false
var _told_full := false
## `{ id: Callable }`: what to start again once there is internet, or room.
var _again := {}


func _init(activity: Activity) -> void:
	_activity = activity


## How `service` took its key: only "ok" and "refused" say something about it.
## `told`: the player sees it on another page already.
func key(service: String, how: String, told := false) -> void:
	if how not in ["ok", "refused"] or not Accounts.refuse(service, how == "refused"):
		return
	if how == "refused":
		if told:
			_activity.seen_needs = _activity.seen_needs + ["key/" + service]
		else:
			_activity.say("key/" + service, "bad", REFUSED[service][0])
	changed.emit()


## Something was needed and there is no internet. On a handheld that is normal:
## one line in a session, and no dot stays.
func offline(id: String, again: Callable) -> void:
	_again[id] = again
	var p := Activity.past("bad", "No internet", "Covers will come when you are online")
	p.is_mild = true
	p.again = _retry
	p.can = _can_retry
	_activity.add("offline", p, not _told_offline)
	_told_offline = true


## Something could not be kept.
func unwritten(is_full: bool) -> void:
	if _told_full:
		return
	_told_full = true
	var p := Activity.past("bad", "This device is full" if is_full else "Uchii could not save something", "New pictures and settings cannot be saved. Free some space, then try again." if is_full else "New pictures and settings may be lost.")
	p.again = _retry
	p.can = _can_retry
	_activity.add("full", p)


## `id` waits for room on the drive.
func wants(id: String, again: Callable) -> void:
	_again[id] = again


func _can_retry() -> bool:
	return not _again.is_empty()


## The player asked for it, so it is told again if it still fails.
func _retry() -> void:
	_told_offline = false
	_told_full = false
	_activity.forget("offline")
	_activity.forget("full")
	var all := _again.values()
	_again.clear()
	for again: Callable in all:
		again.call()
