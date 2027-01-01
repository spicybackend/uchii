class_name RommRequest
extends RefCounted
## One question to a RomM server, or another one that may fall silent, asked and
## read on a thread of its own. For a file see RommFile.
##
## Godot's HTTPRequest is not used, for two reasons. On a thread it waits for
## the next byte and cannot be ended before that comes, so a server that falls
## silent would stop the picture. Without one it takes a small piece in each
## frame, and we draw few frames when nothing moves. This one looks whether
## there is something, and sleeps a little when there is not. It never follows
## a redirect.

## So much is sent at once.
const SEND := 1 << 16

## Set before `start`.
var method := HTTPClient.METHOD_GET
var address := ""
var path := ""
var headers := PackedStringArray()
var body := ""
## Sent instead of `body`, a piece at a time.
var raw := PackedByteArray()
var with_key := false
## Seconds without a sign of life, and for all of it.
var patience := 12.0
var patience_all := 180.0
## Seconds until the answer begins, or 0 for `patience`.
var patience_answer := 0.0
## The largest answer we take, in bytes.
var most := 0
## Reads the parsed answer on the thread, see RommApi. Without it the bytes
## are the answer.
var read := Callable()
var done := Callable()

## What came of it.
var how := ""
## The number the server answered with, and its clock then, 0 when unknown.
var code := 0
var date := 0
var what: Variant = null
## Bytes of `raw` that are sent, also while the rest still goes.
var poured := 0
## Bytes of the answer that are here, also while the rest still comes, and how
## many it has, below 1 while that is not known.
var came := 0
var whole := 0
## Somebody was there, whatever came of it then.
var reached := false

var _stop := false
var _thread := Thread.new()


## `after` is called on the main thread with this request.
func start(after: Callable) -> void:
	_thread.start(RommRequest._run.bind(self, after))


## Ends it soon, without waiting for that: `after` still comes.
func stop() -> void:
	_stop = true


## Ends it soon, wherever it is, and waits for that. Main thread.
func finish(now := false) -> void:
	_stop = _stop or now
	if _thread.is_started():
		_thread.wait_to_finish()


static func _run(r: RommRequest, after: Callable) -> void:
	var client := HTTPClient.new()
	r._work(client)
	client.close()
	after.call_deferred(r)


func _work(client: HTTPClient) -> void:
	var bytes := PackedByteArray()
	how = _fetch(client, bytes)
	if how in ["ok", "no"] and read.is_valid():
		var j := JSON.new()
		var json: Variant = j.data if j.parse(bytes.get_string_from_utf8()) == OK else null
		if how == "ok":
			what = read.call(json)
			how = "ok" if what != null else "broken"
		else:
			how = RommApi.WAITING.get(json.get("detail") if json is Dictionary else null, "other")
	elif how == "ok":
		what = bytes
	elif how == "no":
		how = "other"


## Asks, and waits until the answer begins. "" when it does.
func _ask(client: HTTPClient, with: PackedStringArray, end: int) -> String:
	var parts := RommAddress.parts(address)
	var plain := RommAddress.is_plain(address)
	if client.connect_to_host(parts[0], parts[1], null if plain else TLSOptions.client()) != OK:
		return "offline"
	if not _wait(client, [HTTPClient.STATUS_RESOLVING, HTTPClient.STATUS_CONNECTING], end):
		return "offline"
	if client.get_status() == HTTPClient.STATUS_TLS_HANDSHAKE_ERROR:
		reached = true
		return "unsafe"
	reached = client.get_status() == HTTPClient.STATUS_CONNECTED
	if not reached or client.request(method, parts[2] + path, with if raw.is_empty() else with + PackedStringArray(["Content-Length: %d" % raw.size()]), body) != OK or not _pour_out(client, end):
		return "offline"
	if not _wait(client, [HTTPClient.STATUS_REQUESTING], end, patience_answer if patience_answer > 0.0 else patience) or not client.has_response():
		return "offline"
	return ""


## Sends `raw`. Godot would send all of it before it looks at anything else, so
## a server that stops reading could never be left. True also when the server
## answers before it has all of it: something in front of it may take less.
func _pour_out(client: HTTPClient, end: int) -> bool:
	var at := 0
	var last := Time.get_ticks_msec()
	if not raw.is_empty():
		# This sends what comes before it: a few lines, so in one go.
		client.poll()
	while at < raw.size():
		if at > 0:
			client.poll()
			if client.get_status() != HTTPClient.STATUS_REQUESTING:
				return client.has_response()
		var got := (client.connection as StreamPeer).put_partial_data(raw.slice(at, at + SEND))
		var now := Time.get_ticks_msec()
		if got[0] != OK or _stop or now > end or now - last > patience * 1000:
			client.poll()
			return client.has_response()
		at += got[1]
		poured = at
		if got[1] > 0:
			last = now
		else:
			OS.delay_msec(2)
	return true


func _outcome(answered: int) -> String:
	return RommApi.outcome(answered, with_key)


## Fills `into`, and says how it went. "no" is an answer that says why not.
func _fetch(client: HTTPClient, into: PackedByteArray) -> String:
	var end := Time.get_ticks_msec() + int(patience_all * 1000)
	var problem := _ask(client, headers, end)
	if problem != "":
		return problem
	code = client.get_response_code()
	var answer := _outcome(code)
	if answer not in ["ok", "no"]:
		return answer
	var length := client.get_response_body_length()
	if length > most:
		return "broken"
	whole = length
	var last := Time.get_ticks_msec()
	while client.get_status() == HTTPClient.STATUS_BODY:
		# Also while data keeps coming: somebody may wait for the end of this.
		if _stop or Time.get_ticks_msec() > end:
			return "offline"
		client.poll()
		var piece := client.read_response_body_chunk() if client.get_status() == HTTPClient.STATUS_BODY else PackedByteArray()
		var now := Time.get_ticks_msec()
		if not piece.is_empty():
			into.append_array(piece)
			came = into.size()
			last = now
			if into.size() > most:
				return "broken"
		elif now - last > patience * 1000:
			return "offline"
		else:
			OS.delay_msec(1)
	# The connection ended before the answer did.
	if into.size() < length or client.get_status() == HTTPClient.STATUS_CONNECTION_ERROR:
		return "offline"
	return answer


## Waits while the client is in one of these states. False when it takes too
## long.
func _wait(client: HTTPClient, states: Array, end: int, most_ := patience) -> bool:
	end = mini(end, Time.get_ticks_msec() + int(most_ * 1000))
	while client.get_status() in states:
		if _stop or Time.get_ticks_msec() > end:
			return false
		client.poll()
		OS.delay_msec(1)
	return true
