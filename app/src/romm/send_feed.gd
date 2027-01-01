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
var _lost: Array[SendJob] = []
var _why := ""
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
		_lost.append(j)
		_why = why if _why == "" else _why
		_moved())
	send.stopped.connect(func(_j: SendJob) -> void:
		_of = maxi(0, _of - 1)
		_moved())
	send.waits_for_server.connect(func(how: String) -> void:
		_trouble.key("romm", how)
		if how != "refused":
			_activity.say("upload/", "bad", "Your games wait to be sent"))


static func _short(title: String) -> String:
	return title if title.length() <= 30 else title.left(29).strip_edges() + "…"


func _moved() -> void:
	if _send.is_judging():
		return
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
	var got := _send.got(j) if j else 0
	var all := _bytes
	var there := _bytes
	var next := ""
	var more := 0
	# Plain steps, as this goes through thousands several times a second.
	for o in _send.games():
		var size := 0
		var is_whole := true
		for f: Array in o.files:
			size += f[2]
			is_whole = is_whole and o.sent.has(f[0])
		all += size
		sent += 1 if is_whole else 0
		if o == j:
			there += got
			continue
		if is_whole:
			there += size
		elif not o.sent.is_empty() or o.next > 0:
			there += o.done()
		if not o.is_landed:
			next = o.title if more == 0 else next
			more += 1
	var about := "%d of %d sent" % [sent, _of]
	if not _lost.is_empty():
		about += ", %d not sent" % _lost.size()
	var many := Activity.Many.new()
	many.stop_title = "Stop sending"
	many.stop_detail = "What was sent stays on your server"
	if j == null:
		many.pill = "Waiting for RomM"
		_activity.go(ID, "Waiting for RomM to find them", about, "", -1.0, _stop, Callable(), true, many)
		return
	many.title = j.title
	many.value = got / maxf(1.0, j.size())
	many.detail = "%s, %s of %s" % [RomSystems.name_of(j.system), RommWords.size(got), RommWords.size(j.size())]
	many.then(next, more)
	_activity.go(ID, "Sending %d games" % _of, "%s, %s of %s" % [about, RommWords.size(there), RommWords.size(all)], "%d of %d" % [sent, _of], there / maxf(1.0, all), _stop, Callable(), true, many)


func _stop() -> void:
	_send.stop_all(_send.games().duplicate())


## Once nothing more goes.
func _tell() -> void:
	if not _came.is_empty():
		var p := Activity.past("good", _short(_came[0]) + " is on your server" if _came.size() == 1 else "%d games are on your server" % _came.size(), "Sent from this device")
		_activity.add("upload/sent", p)
	if not _lost.is_empty():
		var p := Activity.past("bad", _short(_lost[0].title) + " was not sent", _why)
		if _lost.size() > 1:
			p.title = "%d games were not sent" % _lost.size()
			p.detail += " Not sent: " + RommWords.names(_lost.map(func(j: SendJob) -> String: return j.title))
		# One that is not on this device any more cannot be tried again.
		var files := {}
		for j in _lost:
			files[j.key] = j.files
		var some: Array[Game] = _roms.roms.filter(func(g: Game) -> bool: return files.has(g.key()))
		if not some.is_empty():
			p.again = _send.add_all.bind(some, files)
		_activity.add("upload/lost", p)
	_came.clear()
	_lost.clear()
	_why = ""
	_bytes = 0
	_of = 0
