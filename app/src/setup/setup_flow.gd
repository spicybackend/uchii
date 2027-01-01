class_name SetupFlow
extends RefCounted
## The setup as a whole, for main.gd: begins it for a new player, keeps its
## place for the next start, and opens it again from the settings.

## The first setup is over, or was skipped.
signal over
## Start fresh: everything in use has to follow what SetupReset did. `had`: the
## accounts there were.
signal reset(had: Array)

var desk: SetupDesk
## The step to go on at, until `begin`.
var step := SetupStart.wanted()
## The first setup goes on. Until it is over nothing else opens by itself, and
## the home screen has no fixed places yet.
var is_first := step != ""

var _open: Callable
var _drop: Callable
var _drop_all: Callable


## `open`, `drop`, `drop_all`: what main.gd does with layers.
func _init(open: Callable, drop: Callable, drop_all: Callable) -> void:
	_open = open
	_drop = drop
	_drop_all = drop_all
	# Before anything else writes a setting, or this player is no longer new.
	if is_first and Prefs.read(SetupStart.STEP) == "":
		if SetupStart.is_new():
			SetupStart.first_choices()
		SetupStart.note(step)


## Shows it at the start, when it is wanted.
func begin() -> void:
	if not is_first:
		return
	var walk := SetupWalk.new(desk, step)
	walk.came_to.connect(SetupStart.note)
	walk.ended.connect(func(_skipped: bool) -> void:
		is_first = false
		SetupStart.over(desk.count())
		_drop_all.call()
		over.emit())
	_open.call(walk)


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
		SetupStart.over(desk.count())
		_drop_all.call())
	_open.call(walk)


func _ask_fresh() -> void:
	var ask := SetupFresh.new()
	ask.wanted.connect(_fresh)
	_open.call(ask)


func _fresh(parts: Array) -> void:
	var had: Array = Accounts.SERVICES.keys().filter(func(s: String) -> bool: return Accounts.has(s)) if "accounts" in parts else []
	SetupReset.run(parts)
	_forget()
	is_first = true
	step = SetupStart.STEPS[0]
	SetupStart.first_choices()
	SetupStart.note(step)
	_drop_all.call()
	reset.emit(had)
	begin()
