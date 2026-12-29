class_name Reports
extends Node
## Sends reports to Uchii's maker, on Sentry. One when the player has read it
## and sends it, or by itself once the player has said yes; never before.
## Everything goes out here, and only after Problems.clean.

## Not a secret: it can only be used to send.
const TO := "https://5deb69b6c3278740cd6f9a374af462de@o4512686273527808.ingest.de.sentry.io/4512686295613520"
const PREF := "reports/auto"
## By itself, in one session. The free plan has 5000 a month for all players.
const MOST := 10

var _count := 0


func _ready() -> void:
	Problems.heard = _heard


func _exit_tree() -> void:
	Problems.heard = Callable()


## Another address for tests. "off" sends nothing at all.
static func address() -> String:
	var other := OS.get_environment("UCHII_REPORTS")
	return other if other != "" else TO


static func is_possible() -> bool:
	return not parts(address()).is_empty()


static func is_on() -> bool:
	return is_possible() and Prefs.read(PREF) == "on"


## Something broke just now.
func _heard(p: Dictionary) -> void:
	if is_on() and _count < MOST:
		_count += 1
		_post(problem(p.what, p.frames, "error"), Callable())


## The crash of the last session. The computer was in no state to send it then.
func send_crash() -> void:
	var c := Problems.crash_in(Problems.log_before)
	var event := problem(c.what, c.frames, "fatal")
	event.extra = {"log": "\n".join(Problems.last_lines(Problems.log_before))}
	_post(event, Callable())


## What the player has read. `done` gets whether it arrived.
func send(kind: String, text: String, done: Callable) -> void:
	var event := _event("info")
	event.message = {"formatted": "Report: " + kind}
	event.fingerprint = ["player", kind]
	event.extra = {"report": text}
	_post(event, done)


## Sentry puts the same ones together by their frames, the outermost first.
static func problem(what: String, frames: Array, level: String) -> Dictionary:
	var out := _event(level)
	var list := frames.map(func(f: Array) -> Dictionary: return {"filename": f[0].trim_prefix("res://"), "function": f[2], "lineno": f[1], "in_app": f[0].begins_with("res://")})
	list.reverse()
	out.exception = {"values": [{"type": "Crash" if level == "fatal" else "Script error", "value": what, "stacktrace": {"frames": list}}]}
	return out


static func _event(level: String) -> Dictionary:
	var facts := Problems.facts()
	return {
		"event_id": Crypto.new().generate_random_bytes(16).hex_encode(), "timestamp": Time.get_unix_time_from_system(), "platform": "other", "level": level,
		# Sentry must not note where a report came from. Without the address it
		# would still look up the city, unless a place is there already.
		"sdk": {"name": "uchii", "version": "1", "settings": {"infer_ip": "never"}},
		"user": {"geo": {"region": "Unknown"}},
		"release": "uchii@" + facts.Uchii, "environment": "production" if OS.has_feature("template") else "development",
		"tags": {"device": facts.Device.left(200), "system": facts.System.left(200), "mode": facts.Mode, "graphics": facts.Graphics.left(200)},
	}


func _post(event: Dictionary, done: Callable) -> void:
	var to := parts(address())
	if to.is_empty():
		Web.tell(done, false)
		return
	var h := HTTPRequest.new()
	h.timeout = 20
	add_child(h)
	h.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
		h.queue_free()
		Web.tell(done, result == HTTPRequest.RESULT_SUCCESS and code == 200))
	if h.request(to.url, ["Content-Type: application/x-sentry-envelope", "X-Sentry-Auth: Sentry sentry_version=7, sentry_client=uchii/1, sentry_key=" + to.key], HTTPClient.METHOD_POST, envelope(event)) != OK:
		h.queue_free()
		Web.tell(done, false)


## `{ url, key }` from an address like https://key@host/number.
static func parts(dsn: String) -> Dictionary:
	var r := RegEx.create_from_string("^(https?)://(\\w+)@([^/]+)/(\\d+)$").search(dsn)
	return {"url": "%s://%s/api/%s/envelope/" % [r.get_string(1), r.get_string(3), r.get_string(4)], "key": r.get_string(2)} if r else {}


static func envelope(event: Dictionary) -> String:
	var body := JSON.stringify(event)
	return "%s\n%s\n%s\n" % [JSON.stringify({"event_id": event.event_id}), JSON.stringify({"type": "event", "length": body.to_utf8_buffer().size()}), body]
