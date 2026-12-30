class_name StartWatch
extends Node
## Watches a store game from the press until its window comes. No store tells
## Uchii how a start went, so this goes by what can be seen from outside.

## The game does not come, and why, see StartCheck.words.
signal over(game: Game, how: String)
## It came after all, when nobody waited any more.
signal came(game: Game)

const WAIT := 60000
## Between two looks while something works on it.
const AGAIN := 15000
## A program that ended with an error may still have passed the game on.
const GRACE := 5000
## Heroic that ends sooner has only passed it on to one that was open already.
const PASSED_ON := 15000
## After this a window that comes has nothing to do with the start.
const LATE := 180000

var clock := func() -> int: return Time.get_ticks_msec()
var runs := func(pid: int) -> bool: return OS.is_process_running(pid)
var code_of := func(pid: int) -> int: return OS.get_process_exit_code(pid)
## See StartCheck.look. On a worker.
var look := StartCheck.look

var _game: Game
var _pid := 0
var _since := 0
var _next := 0
var _ended := -1
var _code := 0
## Goes up with each start and end, so that a late answer is not about another.
var _turn := 0
var _looking := false
var _late: Game
var _beat := Timer.new()


func _init() -> void:
	_beat.wait_time = 1.0
	_beat.timeout.connect(_tick)
	add_child(_beat)


## `pid`: the program that starts it, or -1 when that is not known.
func begin(g: Game, pid: int) -> void:
	_turn += 1
	_game = g
	_pid = pid
	_since = clock.call()
	_next = _since + WAIT
	_ended = -1
	_code = 0
	_looking = false
	_late = null
	if is_inside_tree():
		_beat.start()


## The game is in front, or the player went back.
func stop() -> void:
	_turn += 1
	_game = null
	_late = null
	_beat.stop()


func _tick() -> void:
	if _game == null or _looking:
		return
	var now: int = clock.call()
	if _pid > 0 and _ended < 0 and not runs.call(_pid):
		_ended = now
		_code = code_of.call(_pid)
		if _code > 0:
			_next = mini(_next, now + GRACE)
		elif _game.by_heroic() and now - _since > PASSED_ON:
			_finish("ended")
			return
	if now >= _next:
		_ask(_answered)


func _ask(then: Callable) -> void:
	_looking = true
	WorkerThreadPool.add_task(StartWatch._look.bind(get_instance_id(), _turn, look, _game if _game else _late, _pid > 0 and _ended < 0, then.get_method()))


## On a worker. Uchii may have been closed meanwhile.
static func _look(id: int, turn: int, how: Callable, g: Game, is_running: bool, then: StringName) -> void:
	_hand.call_deferred(id, turn, how.call(g, is_running), then)


static func _hand(id: int, turn: int, how: String, then: StringName) -> void:
	var w := instance_from_id(id) as StartWatch
	if w and w._turn == turn:
		w._looking = false
		w.call(then, how)


func _answered(how: String) -> void:
	if how == "busy":
		_next = clock.call() + AGAIN
	else:
		_finish(how if how != "" else "failed" if _code > 0 else "silent")


func _finish(how: String) -> void:
	var g := _game
	_turn += 1
	_game = null
	_beat.stop()
	over.emit(g, how)
	# Whoever heard that may have stopped this.
	if _game == null:
		_late = g


## Something else is in front now. If it is the game after all, that has to be
## told: it was only slow.
func left() -> void:
	if _late and not _looking and clock.call() - _since < LATE:
		_ask(_answered_late)


func _answered_late(how: String) -> void:
	if how == "busy" and _late:
		var g := _late
		_late = null
		came.emit(g)
