class_name InstallQueue
extends Node
## Installs several emulators one after another through the FlatpakInstall it is
## given, which takes one at a time. Goes on while pages are closed.

signal changed
## Nothing waits any more.
signal finished

## { id: reason }, one failure does not stop the others.
var failed := {}

var _installer: FlatpakInstall
var _waiting: Array[String] = []
var _now := ""
var _done := 0


func _init(installer: FlatpakInstall) -> void:
	_installer = installer
	_installer.done.connect(_ended)


## Emulator ids; twice the same counts once.
func add(ids: Array) -> void:
	for id: Variant in ids:
		if id is String and id != _now and id not in _waiting and Emulators.package(id) != "":
			failed.erase(id)
			_waiting.append(id)
	_next()


## The one now and all that wait.
func stop() -> void:
	_waiting.clear()
	if _now != "":
		_installer.cancel()
	_next()


func is_busy() -> bool:
	return _now != "" or not _waiting.is_empty()


## Emulator id, or "".
func now() -> String:
	return _now


## [number of the one now, of how many]
func counts() -> Array:
	return [_done + int(_now != ""), _done + int(_now != "") + _waiting.size()]


func _next() -> void:
	if _now == "" and _installer.id == "" and not _waiting.is_empty():
		_now = _waiting.pop_front()
		_installer.install(Emulators.package(_now))
	changed.emit()


func _ended(what: String, problem: String) -> void:
	if _now == "" or what != Emulators.package(_now):
		return
	if problem != "":
		failed[_now] = problem
	_done += 1
	_now = ""
	_next()
	if not is_busy():
		_done = 0
		finished.emit()
