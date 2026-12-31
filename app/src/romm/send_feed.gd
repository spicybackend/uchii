class_name SendFeed
extends RefCounted
## Tells Activity what goes on with games on their way to the player's RomM
## server. One line while they go, and one message once all of them are there.

const ID := "upload"

var _activity: Activity
var _trouble: Trouble
var _send: RommSend
var _roms: RomLibrary
## Titles of those that are there, and of those that did not work.
var _came: Array[String] = []
var _lost: Array[Game] = []
var _why := ""
## How many there are in this round.
var _of := 0


func _init(activity: Activity, trouble: Trouble, send: RommSend, roms: RomLibrary) -> void:
	_activity = activity
	_trouble = trouble
	_send = send
	_roms = roms
	send.changed.connect(_moved)
	send.arrived.connect(func(j: SendJob, _was_there: bool) -> void:
		_came.append(j.title)
		_moved())
	send.landed.connect(func(j: SendJob) -> void:
		_activity.add("upload/landed", Activity.past("good", "%s was sent" % _short(j.title), "RomM shows it after its next scan. You can start one there.")))
	send.failed.connect(func(j: SendJob, why: String) -> void:
		var g := _find(j.key)
		if g:
			_lost.append(g)
		_why = why if _why == "" else _why
		if g == null:
			_activity.add("upload/lost", Activity.past("bad", "%s was not sent" % _short(j.title), why))
		_moved())
	send.stopped.connect(func(_j: SendJob) -> void:
		_of = maxi(0, _of - 1)
		_moved())
	send.waits_for_server.connect(func(how: String) -> void:
		_trouble.key("romm", how)
		if how != "refused":
			_activity.say("upload/", "bad", "Your games wait to be sent"))


func _find(key: String) -> Game:
	for g in _roms.roms:
		if g.key() == key:
			return g
	return null


static func _short(title: String) -> String:
	return title if title.length() <= 30 else title.left(29).strip_edges() + "…"


func _moved() -> void:
	var left := _send.games().size()
	_of = maxi(_of, left + _came.size() + _lost.size())
	if left > 0 and _send.is_going():
		_show(left)
	else:
		_activity.drop(ID)
	if left == 0 or not _send.is_going() and _send.current() == null:
		_tell()


func _show(left: int) -> void:
	var j := _send.current()
	# Those that were sent stay in the queue until RomM shows them, and it is only
	# asked to look once all were sent.
	var n := _of - _send.games().filter(func(o: SendJob) -> bool: return not o.is_sent()).size() + 1
	var far := "%d of %d" % [n, _of] if _of > 1 else ""
	if j == null:
		_activity.go(ID, "Waiting for RomM to find it" if left == 1 else "Waiting for RomM to find them", "%s were sent" % GameShelf.count(left) if left > 1 else _short(_send.games()[0].title), "", -1.0, _stop)
		return
	var got := _send.got(j)
	var value := got / maxf(1.0, j.size())
	_activity.go(ID, "Sending " + _short(j.title), "%s of %s" % [RommWords.size(got), RommWords.size(j.size())], far if far != "" else "%d%%" % int(value * 100), value, _stop)


func _stop() -> void:
	_send.stop_all(_send.games().duplicate())


## Once nothing more goes.
func _tell() -> void:
	if not _came.is_empty():
		var p := Activity.past("good", _short(_came[0]) + " is on your server" if _came.size() == 1 else "%d games are on your server" % _came.size(), "Sent from this device")
		_activity.add("upload/sent", p)
	if not _lost.is_empty():
		var some: Array[Game] = _lost.duplicate()
		var p := Activity.past("bad", _short(some[0].plain_title()) + " was not sent" if some.size() == 1 else "%d games were not sent" % some.size(), _why)
		p.again = _send.add_all.bind(some)
		_activity.add("upload/lost", p)
	_came.clear()
	_lost.clear()
	_why = ""
	_of = 0
