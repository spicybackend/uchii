class_name SaveStanding
## How the save of a game stands between this device and the server, for the
## list of saves. It tells what SaveTrip would find, by the same rules, and does
## nothing about it.

const SAME := "same"
const HERE := "here"
const THERE := "there"
const WAITS := "waits"
const ASK := "ask"
const NEWER_HERE := "newer_here"
const NEWER_THERE := "newer_there"
## It stays here. The server can have one from before all the same.
const NOT_KEPT := "not_kept"
## The server was not asked yet, or did not answer.
const LATER := "later"
## Nothing anywhere.
const NONE := ""

const NAMES := {
	ASK: "Two saves to choose from", WAITS: "Waits to be sent", NEWER_THERE: "Newer on your server", NEWER_HERE: "Newer here", SAME: "The same on both",
	HERE: "Only here", THERE: "Only on your server", NOT_KEPT: "Not sent to your server", LATER: "Not checked yet",
}
const ICONS := {
	ASK: "question", WAITS: "clock", NEWER_THERE: "cloud", NEWER_HERE: "game-controller", SAME: "check-circle", HERE: "game-controller", THERE: "cloud", NOT_KEPT: "hard-drives", LATER: "",
}


## With what the server has just said. `here` is `[save, state]`, as SaveJudge
## wants it, and `core` the one the game starts with. Gives `[how, the snapshot
## it is about or null, whether that is of another kind of emulator]`.
static func live(note: Dictionary, here: Array, channels: Array, system: String, core: String, states: bool) -> Array:
	var c: SaveChannel = SaveChannel.pick(channels, note.channel, system, core).channel
	var there := c.now if c else null
	if there and there.is_unread():
		SaveTrip.know(there, note, c.id)
	var j := SaveTrip.Job.new()
	j.core = core
	j.states = states
	var there_is := SaveTrip.marks(there, j) if there else []
	var n := note.duplicate(true)
	if there and not n.tried.is_empty() and SaveJudge.are_same(n.tried, there_is):
		n.merge({"channel": c.id, "id": there.id, "was": n.tried, "states": states}, true)
	var was: Array = n.was if c == null or n.channel == c.id else []
	if states and not n.states and there and there_is[1] != "":
		was = []
	elif not was.is_empty() and not (states and n.states):
		was = [was[0], ""]
	var how := NONE
	match SaveJudge.judge(here, was, there_is, there != null and there.id != n.id):
		SaveJudge.SAME: how = SAME
		SaveJudge.NOTHING: how = SAME if there else HERE if here != ["", ""] else NONE
		SaveJudge.SEND: how = WAITS if n.waits else NEWER_HERE if there else HERE
		SaveJudge.FETCH: how = NEWER_THERE if here != ["", ""] else THERE
		SaveJudge.ASK: how = ASK
	if not n.ask.is_empty():
		how = ASK
	if there:
		return [how, there, false]
	var other := newest(channels)
	return [THERE if how == NONE and other else how, other, other != null]


## The newest there is in any of them, or null.
static func newest(channels: Array) -> SaveSnap:
	var out: SaveSnap = null
	for c: SaveChannel in channels:
		if c.now and (out == null or c.now.at > out.at):
			out = c.now
	return out


## Without an answer, from what was noted the last time: `[how, what to say]`.
static func remembered(note: Dictionary, here: Array) -> Array:
	if not note.ask.is_empty():
		return [ASK, NAMES[ASK]]
	if note.waits and here != ["", ""]:
		return [WAITS, NAMES[WAITS]]
	if note.id <= 0:
		return [LATER, NAMES[LATER]]
	if here == ["", ""]:
		return [LATER, "On your server last time"]
	# The state is left out where it was not looked at.
	var is_as_then: bool = not note.was.is_empty() and note.was[0] == here[0] and (not note.states or here[1] == "" or note.was[1] == here[1])
	return [LATER, "On both last time" if is_as_then else "Changed here since"]


## The device a snapshot is from, for the player, as SaveTrip says it.
static func by(s: SaveSnap) -> String:
	if s.device != "" and s.device == Accounts.read("romm", "device_id"):
		return "this device"
	var name_ := s.by.trim_prefix("Uchii on ").left(24)
	return name_ if name_ not in ["", "Uchii"] else "another device"


## When it was made, by the clock here, or 0. The clock of the server can be
## another one, so its age is worked out with that.
static func made(s: SaveSnap, a: SavesAsk.Answer) -> int:
	return a.at - maxi(0, a.at_there - s.at) if s.at > 0 and a.at_there > 0 else 0
