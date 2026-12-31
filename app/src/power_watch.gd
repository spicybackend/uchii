class_name PowerWatch
extends Node
## Looks at the battery and the charger every few seconds, so that a plug that
## goes in or out shows right away. Some devices take a moment to answer, and
## Windows is asked through a program, so a worker does it.

## Not the time left, which is different at every look.
signal changed

const EVERY := 2.0

## As SystemStatus.power gives it.
var now: Array = SystemStatus.NO_POWER
var look := SystemStatus.power
## Not worth it while nobody sees the answer.
var may := func() -> bool: return true

var _looking := false


func _ready() -> void:
	var beat := Timer.new()
	beat.wait_time = EVERY
	beat.autostart = true
	beat.timeout.connect(ask)
	add_child(beat)
	ask()


func ask() -> void:
	if _looking or not may.call():
		return
	_looking = true
	# Uchii may close before the answer is there.
	var id := get_instance_id()
	var how := look
	WorkerThreadPool.add_task(func() -> void: _tell.call_deferred(id, how.call()))


static func _tell(id: int, got: Array) -> void:
	var to := instance_from_id(id) as PowerWatch
	if to:
		to._take(got)


func _take(got: Array) -> void:
	_looking = false
	var is_new := got.slice(0, 3) != now.slice(0, 3)
	now = got
	if is_new:
		changed.emit()
