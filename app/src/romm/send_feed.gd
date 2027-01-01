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
## `{ key: its files }` of those that did not work, for the next try.
var _packs := {}
## How many did not work and are not on this device any more.
var _gone := 0
## Bytes of those that are there.
var _bytes := 0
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
		_bytes += j.size()
		_moved())
	send.landed.connect(func(j: SendJob) -> void:
		_activity.add("upload/landed", Activity.past("good", "%s was sent" % _short(j.title), "RomM shows it after its next scan. You can start one there.")))
	send.failed.connect(func(j: SendJob, why: String) -> void:
		var g := _find(j.key)
		if g:
			_lost.append(g)
			_packs[j.key] = j.files
		_why = why if _why == "" else _why
		if g == null:
			_gone += 1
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
	_of = maxi(_of, left + _came.size() + _lost.size() + _gone)
	if left > 0 and _send.is_going():
		_show(left)
	else:
		_activity.drop(ID)
	if left == 0 or not _send.is_going() and _send.current() == null:
		_tell()


func _show(left: int) -> void:
	var j := _send.current()
	if _of > 1:
		_show_many(j)
		return
	var title := _short(_send.games()[0].title)
	if j == null:
		_activity.go(ID, "Waiting for RomM to find it", title, "", -1.0, _stop)
		return
	var got := _send.got(j)
	var value := got / maxf(1.0, j.size())
	_activity.go(ID, "Sending " + title, "%s of %s" % [RommWords.size(got), RommWords.size(j.size())], "%d%%" % int(value * 100), value, _stop)


## One line for all of them. The one now is in there once it is opened.
func _show_many(j: SendJob) -> void:
	# Those that were sent stay in the queue until RomM shows them, and it is only
	# asked to look once all were sent.
	var sent := _came.size()
	for o in _send.games():
		sent += 1 if o.is_sent() else 0
	var about := "%d of %d sent" % [sent, _of]
	if not _lost.is_empty() or _gone > 0:
		about += ", %d not sent" % (_lost.size() + _gone)
	var many := Activity.Many.new()
	many.stop_title = "Stop sending"
	many.stop_detail = "What was sent stays on your server"
	if j == null:
		many.pill = "Waiting for RomM"
		_activity.go(ID, "Waiting for RomM to find them", about, "", -1.0, _stop, Callable(), true, many)
		return
	var got := _send.got(j)
	var all := _bytes
	var there := _bytes
	var names := []
	for o in _send.games():
		all += o.size()
		there += got if o == j else o.done()
		if o != j and not o.is_landed:
			names.append(o.title)
	many.title = j.title
	many.value = got / maxf(1.0, j.size())
	many.detail = "%s, %s of %s" % [RomSystems.name_of(j.system), RommWords.size(got), RommWords.size(j.size())]
	many.then(names)
	_activity.go(ID, "Sending %d games" % _of, "%s, %s of %s" % [about, RommWords.size(there), RommWords.size(all)], "%d of %d" % [sent, _of], there / maxf(1.0, all), _stop, Callable(), true, many)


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
		p.again = _send.add_all.bind(some, _packs.duplicate())
		_activity.add("upload/lost", p)
	_came.clear()
	_lost.clear()
	_why = ""
	_packs.clear()
	_gone = 0
	_bytes = 0
	_of = 0
