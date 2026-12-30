class_name ClosingNews
extends RefCounted
## What the player hears about a game being saved as it closes. Activity holds
## it back while a game is in front.

const ID := "closing"

var _activity: Activity


func _init(activity: Activity, player: RomPlayer) -> void:
	_activity = activity
	player.closing.connect(func(g: Game) -> void: _activity.go(ID, "Saving", g.plain_title(), "", -1.0))
	player.kept.connect(_kept)


## It could not be closed now.
func still_saves(g: Game) -> void:
	_activity.drop(ID)
	_activity.add(ID, Activity.past("bad", "Your game is still running", "%s is writing on its memory card. Try again when it is done." % g.plain_title()))


func _kept(g: Game, choice: String, files: Dictionary) -> void:
	_activity.drop(ID)
	var p := about(g, choice, files.how)
	if p:
		# From before Uchii was opened: the list has it, that is enough.
		_activity.add(ID, p, not files.has("late"))


## Null when there is nothing to say.
static func about(g: Game, choice: String, how: String) -> Activity.Past:
	const STILL := "What was saved before is still there."
	match how:
		"kept": return Activity.past("good", "Saved where you left off", g.plain_title())
		"cannot":
			var p := Activity.past("bad", "Your place was not saved", "%s cannot do that for %s." % [Emulators.name_of(choice), g.plain_title()])
			# Nothing is wrong, and nothing can be done about it.
			p.is_mild = true
			return p
		"full": return Activity.past("bad", "Your place was not saved", "%s: this device is full. %s" % [g.plain_title(), STILL])
		"broken": return Activity.past("bad", "Your place was not saved", "%s: it was cut short. %s" % [g.plain_title(), STILL])
		"refused":
			var p := Activity.past("bad", "It started from the beginning", "%s: %s did not know your last place any more. That can happen after it was updated. Your saves in the game are still there." % [g.plain_title(), Emulators.name_of(choice)])
			p.is_mild = true
			return p
		"hung": return Activity.past("bad", "Your place was not saved", "%s did not answer any more. %s" % [g.plain_title(), STILL])
	return null
