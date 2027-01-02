class_name RommPair
extends Node
## Connects Uchii to a RomM server without a password: Uchii asks for a code,
## the player approves it on their own server, and Uchii gets a key that can
## only look at games and fetch them, and keep saves or add games if the player
## wants that.

signal changed
## There is a key now, in Accounts.
signal paired

## "" before anything, "looking", "waiting" for the player, "ok", or what went
## wrong: see RommWords.
var state := ""
## The page on the server to approve it, while `state` is "waiting".
var link := ""
## What the player entered last, for another try.
var typed := ""
var clock := func() -> int: return Time.get_ticks_msec()

var _api: RommApi
var _address := ""
var _secret := ""
var _every := 5
var _until := 0
## Goes up when it starts or stops, so that a late answer is not heard.
var _turn := 0
var _next := Timer.new()


func _init(api: RommApi) -> void:
	_api = api
	_next.one_shot = true
	_next.timeout.connect(_ask)
	add_child(_next)


## `text` is what the player entered, or whoever knows the page on the phone.
func start(text: String) -> void:
	_end("looking")
	typed = text.left(200)
	var found := RommAddress.read(typed)
	if found[0] != "":
		_end(found[0])
		return
	changed.emit()
	_try(found[1], "")


func is_busy() -> bool:
	return state in ["looking", "waiting"]


## It did not work, and the same address can be tried once more.
func can_repeat() -> bool:
	return typed != "" and not is_busy() and state not in ["", "ok", "left", "left_here"]


func repeat() -> void:
	start(typed)


func stop() -> void:
	if is_busy():
		_end("")


## The page for it is gone. A key that comes now is not taken, and nobody is told.
func leave() -> void:
	_turn += 1
	_next.stop()
	_secret = ""


## Forgets the server, and tells it that the key is done with if it lets us.
func forget() -> void:
	var was := ["address", "token", "token_id"].map(func(f: String) -> String: return Accounts.read("romm", f))
	Accounts.forget("romm")
	typed = ""
	_end("left_here")
	var turn := _turn
	_api.sign_out(was[0], was[1], was[2], func(how: String, _what: Variant) -> void:
		# A key that is refused is no longer good either, but 5.0 says the same
		# when it only does not let us.
		if how == "ok" and turn == _turn:
			_end("left"))


func _end(how: String) -> void:
	_turn += 1
	_next.stop()
	_secret = ""
	link = ""
	state = how
	if how != "looking":
		changed.emit()


## Tries one address after the other. `best` is the most telling answer so far.
func _try(addresses: Array[String], best: String) -> void:
	var turn := _turn
	_api.hello(addresses[0], func(how: String, _version: Variant) -> void:
		if turn != _turn:
			return
		if how == "ok":
			_begin(addresses[0])
			return
		if best == "" or (best in ["offline", "moved"] and how != "offline"):
			best = how
		# A port that speaks http does not speak https too. Asking it would only
		# end in a word about certificates.
		var rest: Array[String] = addresses.slice(1)
		if how != "offline" and RommAddress.has_port(addresses[0]):
			rest = rest.filter(func(a: String) -> bool: return RommAddress.is_plain(a) == RommAddress.is_plain(addresses[0]))
		if how != "old" and not rest.is_empty():
			_try(rest, best)
		else:
			_end("old" if how == "old" else best))


func _begin(address: String) -> void:
	var turn := _turn
	var device := Accounts.device()
	if device == "":
		_end("unsaved")
		return
	# Only what is needed: more rights would have to be explained.
	var scopes := RommApi.SCOPES + (RommApi.SAVE_SCOPES if Prefs.read(RommSaves.KEEP) else ([] as Array[String])) + (RommApi.SEND_SCOPES if Prefs.read(RommSend.SEND) else ([] as Array[String]))
	_api.pair(address, device, func(how: String, p: Variant) -> void:
		if turn != _turn:
			return
		if how != "ok":
			_end(how)
			return
		_address = address
		_secret = p.secret
		_every = p.every
		_until = clock.call() + p.seconds * 1000
		link = RommApi.page_url(address, p.path)
		state = "waiting"
		_next.start(_every)
		changed.emit()
	, own_name(), scopes)


## What the server calls this device. With two of them the player has to know
## which save is from which.
static func own_name() -> String:
	var name_: String = Handheld.of([], ButtonIcons.model()).name
	return "Uchii" if name_ == "handheld" else "Uchii on " + name_


func _ask() -> void:
	if state != "waiting":
		return
	if clock.call() >= _until:
		_end("expired")
		return
	_api.approved(_address, _secret, _answered.bind(_turn))


func _answered(how: String, key: Variant, turn: int) -> void:
	if turn != _turn:
		return
	match how:
		"ok": _take(key)
		"waiting", "offline", "busy": _next.start(_every)
		"slow":
			_every += 5
			_next.start(_every)
		_: _end(how)


func _take(key: Dictionary) -> void:
	if not RommApi.SCOPES.all(func(s: String) -> bool: return s in key.scopes):
		_api.sign_out(_address, key.token, key.id, func(_how: String, _what: Variant) -> void: pass)
		_end("rights")
		return
	var old := ["address", "token", "token_id"].map(func(f: String) -> String: return Accounts.read("romm", f)) if Accounts.has("romm") else []
	var is_kept := Accounts.write("romm", {"address": _address, "token": key.token, "token_id": key.id, "saves": "yes" if RommSavesApi.may(key.scopes) else "",
		"send": "yes" if RommSendApi.may(key.scopes) else "no" if Prefs.read(RommSend.SEND) else "", "device_id": key.device})
	if not is_kept:
		old = [_address, key.token, key.id]
	# Connected again: nobody needs the key from before.
	if not old.is_empty():
		_api.sign_out(old[0], old[1], old[2], func(_how: String, _what: Variant) -> void: pass)
	_end("ok" if is_kept else "unsaved")
	if is_kept:
		paired.emit()
