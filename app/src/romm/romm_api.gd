class_name RommApi
extends Node
## Every question Uchii asks a RomM server. Addresses, keys and names of files
## never get into the log, and no answer is taken for granted.
##
## Each function calls `done` with `how` it went and what came of it:
## "ok"       it worked
## "offline"  no answer, or the server has trouble of its own
## "unsafe"   its certificate is not one this computer trusts
## "moved"    it sends us elsewhere. Godot would take the key along to there
## "gate"     something in front of the server wants a sign-in of its own
## "refused"  the key is not good any more
## "busy"     we asked too often
## "old"      RomM before 5.0
## "other"    something answers, but it is not RomM
## "broken"   an answer that makes no sense, or has no end
## While pairing also "waiting", "slow", "denied" and "expired".

## The first with pairing by code.
const OLDEST := 5
const SCOPES: Array[String] = ["platforms.read", "roms.read"]
## So many games in one answer: about 800 KB with their files.
const PAGE := 250
const SMALL := 4 << 20
## A game can be a folder with thousands of files.
const LARGE := 64 << 20
## Pictures are only ever here.
const PICTURES := "/assets/romm/resources/"

## Seconds until we stop waiting: for a few words, and for a whole page.
var patience := 12.0
var patience_long := 90.0


# ---- before there is a key


## Asks `address` who it is. `done` gets the version too.
func hello(address: String, done: Callable) -> void:
	_ask(HTTPClient.METHOD_GET, address, "/api/heartbeat", "", null, _version, func(how: String, version: Variant) -> void:
		if how == "ok" and is_old(version):
			how = "old"
		# Nothing but RomM has a version there.
		_hand(done, "other" if how == "broken" else how, version))


## Starts pairing. `done` gets `{ secret, code, path, seconds, every }`, where
## `path` is the page to approve it.
func pair(address: String, device: String, done: Callable) -> void:
	_ask(HTTPClient.METHOD_POST, address, "/api/auth/device/init", "", {
		"client_device_identifier": device, "name": "Uchii", "client": "uchii",
		"client_version": str(ProjectSettings.get_setting("application/config/version")), "requested_scopes": SCOPES,
	}, _pairing, done)


## Asks whether the player approved. Then `done` gets `{ token, id, scopes }`.
func approved(address: String, secret: String, done: Callable) -> void:
	_ask(HTTPClient.METHOD_POST, address, "/api/auth/device/token", "", {"device_code": secret}, _key, done)


# ---- with the key


## Ends the key itself. Only RomM 5.5 lets a key do that without the right to
## change the account, and only it says which `id` a key has.
func sign_out(address: String, token: String, id: String, done: Callable) -> void:
	if not id.is_valid_int():
		done.call("refused", null)
		return
	_ask(HTTPClient.METHOD_DELETE, address, "/api/client-tokens/" + id, token, null, func(_json: Variant) -> Variant: return true, done)


## `done` gets only how it went, as the other accounts do it.
func check(done: Callable) -> void:
	platforms(func(json: Variant) -> Variant: return true if json is Array else null, func(how: String, _what: Variant) -> void:
		if done.is_valid():
			done.call(how))


## `read` works on a worker, here and below: it gets the parsed answer and
## returns what `done` needs, or null when that makes no sense.
func platforms(read: Callable, done: Callable) -> void:
	_mine("/api/platforms", read, done)


## Games by number, so that new ones do not move the pages. `after` is a time
## of the server: only what changed since then.
func games(offset: int, after: String, read: Callable, done: Callable) -> void:
	_mine("/api/roms?with_files=true&order_by=id&order_dir=asc&limit=%d&offset=%d%s" % [PAGE, offset, "" if after == "" else "&updated_after=" + after.uri_encode()], read, done)


## The numbers of all games there are. What is missing here was removed.
func numbers(read: Callable, done: Callable) -> void:
	_mine("/api/roms/identifiers", read, done)


## The bytes of a picture. RomM needs no key for these, so none is sent.
func picture(path: String, done: Callable) -> void:
	if not is_picture(path):
		done.call("broken", null)
		return
	_ask(HTTPClient.METHOD_GET, Accounts.read("romm", "address"), _encoded(path), "", null, Callable(), done)


## The address of a page of the server, for the player's browser.
static func page_url(address: String, path: String) -> String:
	return _real(address) + path


## Where to fetch one file of a game, and what to send along. Whoever does must
## not follow a redirect either.
static func file_url(id: int, name_: String) -> String:
	return "%s/api/roms/%d/files/content/%s" % [_real(Accounts.read("romm", "address")), id, name_.uri_encode()]


static func headers(token: String) -> PackedStringArray:
	var out := PackedStringArray(["User-Agent: Uchii", "Accept: */*"])
	if token != "":
		out.append("Authorization: Bearer " + token)
	return out


static func is_picture(path: String) -> bool:
	var plain := path.uri_decode()
	return plain.begins_with(PICTURES) and not plain.contains("..") and not plain.contains("\\")


# ---- asking


func _mine(path: String, read: Callable, done: Callable) -> void:
	_ask(HTTPClient.METHOD_GET, Accounts.read("romm", "address"), path, Accounts.read("romm", "token"), null, read, done, LARGE)


## Tests and screenshots talk to a stand-in, whatever the player entered.
static func _real(address: String) -> String:
	var custom := OS.get_environment("UCHII_ROMM")
	return custom if custom != "" else address


func _ask(method: int, address: String, path: String, token: String, body: Variant, read: Callable, done: Callable, most := SMALL) -> void:
	if address == "":
		done.call("offline", null)
		return
	var h := HTTPRequest.new()
	# Not on a thread of its own: Godot waits there for the next byte, and we
	# would wait for that thread, so a server that falls silent would stop the
	# picture. This way it takes one piece in each frame.
	h.use_threads = false
	h.download_chunk_size = 1 << 20
	h.timeout = patience if most == SMALL else patience_long
	h.body_size_limit = most
	h.max_redirects = 0
	add_child(h)
	h.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, bytes: PackedByteArray) -> void:
		h.queue_free()
		var how := outcome(result, code, token != "")
		if how not in ["ok", "no"] or not read.is_valid():
			_hand(done, how if how != "no" else "other", bytes)
		else:
			WorkerThreadPool.add_task(_read.bind(bytes, how, read, done)))
	var head := headers(token)
	if body != null:
		head.append("Content-Type: application/json")
	if h.request(_real(address) + path, head, method, JSON.stringify(body) if body != null else "") != OK:
		h.queue_free()
		_hand(done, "offline", null)


## "ok", or "no" when the answer says why not.
static func outcome(result: int, code: int, with_key: bool) -> String:
	match result:
		HTTPRequest.RESULT_SUCCESS: pass
		HTTPRequest.RESULT_REDIRECT_LIMIT_REACHED: return "moved"
		HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR: return "unsafe"
		HTTPRequest.RESULT_BODY_SIZE_LIMIT_EXCEEDED, HTTPRequest.RESULT_BODY_DECOMPRESS_FAILED, HTTPRequest.RESULT_CHUNKED_BODY_SIZE_MISMATCH: return "broken"
		_: return "offline"
	if code in [200, 201]:
		return "ok"
	if code >= 300 and code < 400:
		return "moved"
	# With a dead key 5.0 answers 403 and 5.5 answers 401. We never ask for
	# more than the key may do, so both mean the same.
	if code in [401, 403]:
		return "refused" if with_key else "gate"
	if code == 429:
		return "busy"
	return "offline" if code >= 500 else "no" if code == 400 else "other"


## On a worker. Static, as the node may be gone before this is done.
static func _read(bytes: PackedByteArray, how: String, read: Callable, done: Callable) -> void:
	var j := JSON.new()
	var json: Variant = j.data if j.parse(bytes.get_string_from_utf8()) == OK else null
	if how == "no":
		_hand.call_deferred(done, WAITING.get(json.get("detail") if json is Dictionary else null, "other"), null)
		return
	var out: Variant = read.call(json)
	_hand.call_deferred(done, "broken" if out == null else "ok", out)


static func _hand(done: Callable, how: String, what: Variant) -> void:
	if done.is_valid():
		done.call(how, what)


# ---- what the answers say


const WAITING := {"authorization_pending": "waiting", "slow_down": "slow", "access_denied": "denied", "expired_token": "expired"}


static func _version(json: Variant) -> Variant:
	var system: Variant = json.get("SYSTEM") if json is Dictionary else null
	return system.VERSION if system is Dictionary and system.get("VERSION") is String else null


## A version without a number is one somebody built. It gets the benefit of
## the doubt.
static func is_old(version: String) -> bool:
	var major := version.trim_prefix("v").get_slice(".", 0)
	return major.is_valid_int() and int(major) < OLDEST


static func _pairing(json: Variant) -> Variant:
	if not json is Dictionary:
		return null
	var secret := StoreFiles.text(json, "device_code")
	var code := StoreFiles.text(json, "user_code")
	var path := StoreFiles.text(json, "verification_path_complete")
	# These go into addresses, a picture and a web page.
	if not _fits(secret, "[A-Za-z0-9._~-]{8,200}") or not _fits(code, "[A-Za-z0-9-]{4,16}") or not _fits(path, "/[A-Za-z0-9][A-Za-z0-9/_-]{0,30}\\?user_code=[A-Za-z0-9-]{4,16}"):
		return null
	return {"secret": secret, "code": code, "path": path, "seconds": clampi(whole(json.get("expires_in")), 30, 3600), "every": clampi(whole(json.get("interval")), 1, 60)}


static func _key(json: Variant) -> Variant:
	if not json is Dictionary or not _fits(StoreFiles.text(json, "access_token"), "[A-Za-z0-9._~+/=-]{8,200}"):
		return null
	var scopes: Variant = json.get("scopes")
	return {"token": json.access_token, "id": str(whole(json.get("id"))) if whole(json.get("id")) > 0 else "", "scopes": scopes if scopes is Array else []}


static func _fits(text: String, shape: String) -> bool:
	return RegEx.create_from_string("^(?:%s)\\z" % shape).search(text) != null


## A whole number from JSON, or 0.
static func whole(v: Variant) -> int:
	return int(v) if v is int or (v is float and is_finite(v) and absf(v) < 9e15) else 0


## RomM puts a time with a space in it behind the address of a picture.
static func _encoded(path: String) -> String:
	var out := PackedStringArray()
	for part in path.get_slice("?", 0).uri_decode().split("/"):
		out.append(part.uri_encode())
	return "/".join(out) + ("?" + path.substr(path.find("?") + 1).uri_encode() if path.contains("?") else "")
