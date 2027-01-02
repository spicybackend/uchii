class_name InstallQueue
extends Node
## Installs several emulators one after another through the FlatpakInstall it is
## given, which takes one at a time and lets go of a second one. Goes on while
## pages are closed.
##
## The player can use that one by hand meanwhile. Then the queue waits for it,
## and takes it as its own if it was next anyway.

signal changed
## Nothing waits any more, also after stop().
signal finished

## { id: reason }, one failure does not stop the others. It stays until that one
## is tried again, or gets here some other way.
var failed := {}

var _installer: FlatpakInstall
var _waiting: Array[String] = []
var _now := ""
## How many of this round are over, whatever came of them.
var _over := 0
var _is_due := false


func _init(installer: FlatpakInstall) -> void:
	_installer = installer
	_installer.done.connect(_ended)
	_installer.changed.connect(_moved)


## Emulator ids; twice the same counts once. One Uchii cannot install is left out.
func add(ids: Array) -> void:
	for id: Variant in ids:
		if id is String and id != _now and id not in _waiting and Emulators.package(id) != "" and not _installer.here.has(Emulators.package(id)):
			failed.erase(id)
			_waiting.append(id)
	_go_on()
	changed.emit()


## What the last look found here, by id.
func found(ids: Array) -> void:
	_installer.here.clear()
	for id: String in ids:
		_installer.here[Emulators.package(id)] = true
		failed.erase(id)


## The one now and all that wait. One the player started by hand goes on.
func stop() -> void:
	if not is_busy():
		return
	_waiting.clear()
	var was := _now
	_now = ""
	if was != "":
		_installer.cancel()
	_rest()


func is_busy() -> bool:
	return _now != "" or not _waiting.is_empty()


## Emulator id, or "": also while another one that was started by hand is not done.
func now() -> String:
	return _now


## Those that come after the one now.
func waiting() -> Array[String]:
	return _waiting.duplicate()


## [number of the one now, or next, of how many]. Both are 0 when nothing waits.
func counts() -> Array:
	return [_over + 1, _over + _waiting.size() + int(_now != "")] if is_busy() else [0, 0]


## The installer got further, began or stopped. It says so too right before it
## tells how one ended, so what that means is looked at once it is through.
func _moved() -> void:
	if is_busy():
		_look_soon()
		changed.emit()


func _look_soon() -> void:
	if not _is_due:
		_is_due = true
		_look.call_deferred()


func _look() -> void:
	_is_due = false
	if _now != "" and _installer.id != Emulators.package(_now):
		# Stopped by hand: nobody tells that it ended.
		_now = ""
		_over += 1
	_go_on()


func _go_on() -> void:
	if _now != "" or _waiting.is_empty():
		if not is_busy() and _over > 0:
			_rest()
		return
	var at := _waiting.find_custom(func(id: String) -> bool: return Emulators.package(id) == _installer.id)
	if at >= 0:
		_now = _waiting.pop_at(at)
	elif _installer.id == "":
		_now = _waiting.pop_front()
		_installer.install(Emulators.package(_now))


func _ended(what: String, problem: String) -> void:
	for id: String in failed.keys():
		# Also when it was tried again by hand and failed: that is news of its own.
		if Emulators.package(id) == what:
			failed.erase(id)
			changed.emit()
	if _now != "" and what == Emulators.package(_now):
		if problem != "":
			failed[_now] = problem
		_now = ""
		_over += 1
	if is_busy() or _over > 0:
		# Not right here: others are still to hear of this one.
		_look_soon()
		changed.emit()


func _rest() -> void:
	_over = 0
	changed.emit()
	finished.emit()
