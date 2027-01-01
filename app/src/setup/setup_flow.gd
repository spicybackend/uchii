class_name SetupFlow
extends RefCounted
## The setup as a whole, for main.gd: begins it for a new player, keeps its
## place for the next start, and opens it again from the settings.

## The first setup is over, or was skipped.
signal over
## Start fresh: everything in use has to follow what SetupReset did.
signal reset(parts: Array)

var desk: SetupDesk
## The step to go on at, until `begin`.
var step := SetupStart.wanted()
## The first setup goes on. Until it is over nothing else opens by itself, and
## the home screen has no fixed places yet.
var is_first := step != ""

## The player is new, and what the system says was not used yet.
var _owes_choices := false
var _open: Callable
var _drop: Callable
var _drop_all: Callable


## `open`, `drop`, `drop_all`: what main.gd does with layers.
func _init(open: Callable, drop: Callable, drop_all: Callable) -> void:
	_open = open
	_drop = drop
	_drop_all = drop_all
	# Before anything else writes a setting, or this player is no longer new.
	_owes_choices = is_first and (SetupStart.is_new() or Prefs.read(SetupStart.STEP) == SetupStart.STEPS[0])
	if is_first:
		SystemClock.ask()
		SetupStart.note(step)


## Shows it at the start, when it is wanted.
func begin() -> void:
	if not is_first:
		return
	var walk := SetupWalk.new(desk, step)
	walk.came_to.connect(func(to: String) -> void:
		_choose_first()
		SetupStart.note(to))
	walk.ended.connect(func(_skipped: bool) -> void:
		_choose_first()
		is_first = false
		SetupStart.over(_count())
		_drop_all.call()
		over.emit())
	_open.call(walk)


func _choose_first() -> void:
	if not _owes_choices:
		return
	_owes_choices = false
	SetupStart.first_choices()
	if Prefs.read(SystemStatus.PREF):
		desk.tools.redraw.call_deferred()


func _count() -> int:
	return -1 if desk.is_looking.call() else desk.count()


# ---- once more


func again() -> void:
	# They say what was so when this page opened.
	_forget()
	var page := SetupAgain.new(desk)
	page.all_wanted.connect(_through)
	page.fresh_wanted.connect(_ask_fresh)
	_open.call(page)


func _forget() -> void:
	desk.unticked.clear()
	desk.folders.clear()
	desk.used.clear()
	if not desk.queue.is_busy():
		desk.asked.clear()


func _through() -> void:
	var walk := SetupWalk.new(desk, SetupStart.STEPS[0], true)
	walk.ended.connect(func(skipped: bool) -> void:
		if skipped:
			_drop.call(walk)
			return
		SetupStart.over(_count())
		_drop_all.call())
	_open.call(walk)


func _ask_fresh() -> void:
	var ask := SetupFresh.new()
	ask.wanted.connect(_fresh.bind(ask))
	_open.call(ask)


func _fresh(parts: Array, ask: SetupFresh) -> void:
	# In one go with the rest: if Uchii ends right now, the setup begins again.
	if not SetupReset.run(parts, {SetupStart.STEP: SetupStart.STEPS[0]}):
		ask.say_it_did_not_work()
		return
	_forget()
	is_first = true
	step = SetupStart.STEPS[0]
	_owes_choices = true
	_drop_all.call()
	reset.emit(parts)
	begin()
