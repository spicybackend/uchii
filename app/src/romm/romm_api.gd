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
## Only asked for when the player keeps saves there too, see RommSaves.
const SAVE_SCOPES: Array[String] = ["assets.read", "assets.write"]
## Only asked for when the player sends games there, see RommSend: to add a
## game, to add a system RomM does not have, and to let it look for new files.
## Only the first is needed.
const SEND_SCOPES: Array[String] = ["roms.write", "platforms.write", "tasks.run"]
## So many games in one answer: about 800 KB with their files.
const PAGE := 250
const SMALL := 4 << 20
## A game can be a folder with thousands of files.
const LARGE := 64 << 20
## Pictures are only ever here.
const PICTURES := "/assets/romm/resources/"

## Seconds without a sign of life until we stop waiting.
var patience := 12.0

var _open: Array[RommRequest] = []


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
func pair(address: String, device: String, done: Callable, name_ := "Uchii", scopes := SCOPES) -> void:
	_ask(HTTPClient.METHOD_POST, address, "/api/auth/device/init", "", {
		"client_device_identifier": device, "name": name_, "client": "uchii",
		"client_version": str(ProjectSettings.get_setting("application/config/version")), "requested_scopes": scopes,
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


## `read` works on a thread, here and below: it gets the parsed answer and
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
	_ask(HTTPClient.METHOD_GET, Accounts.read("romm", "address"), _encoded(path), "", null, Callable(), done, 16 << 20)


## The address of a page of the server, for the player's browser.
static func page_url(address: String, path: String) -> String:
	return _real(address) + path


## Where to fetch one file of a game, and what to send along. Whoever does must
## not follow a redirect either.
static func file_url(id: int, name_: String) -> String:
	return _real(Accounts.read("romm", "address")) + _file_path(id, name_)


static func _file_path(id: int, name_: String) -> String:
	return "/api/roms/%d/files/content/%s" % [id, name_.uri_encode()]


static func headers(token: String) -> PackedStringArray:
	var out := PackedStringArray(["User-Agent: Uchii", "Accept: */*"])
	if token != "":
		out.append("Authorization: Bearer " + token)
	return out


## Fetches one file of a game, `[number, path, bytes, md5]`, into the file
## `into`, or the rest of it, as `note` tells. `done` gets how it went, see
## RommFile.
func file(f: Array, into: String, note: String, done: Callable, path := "") -> RommFile:
	var r := RommFile.new()
	r.address = _real(Accounts.read("romm", "address"))
	r.path = path if path != "" else _file_path(f[0], String(f[1]).get_file())
	r.headers = headers(Accounts.read("romm", "token"))
	r.with_key = true
	r.patience = patience
	r.into = into
	r.note = note
	r.size = f[2]
	r.sum = f[3]
	r.done = done
	_begin(r)
	return r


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
	var r := RommRequest.new()
	r.method = method
	r.address = _real(address)
	r.path = path
	r.headers = headers(token)
	r.with_key = token != ""
	if body != null:
		r.headers.append("Content-Type: application/json")
		r.body = JSON.stringify(body)
	r.patience = patience
	r.most = most
	r.read = read
	r.done = done
	_begin(r)


func _begin(r: RommRequest) -> void:
	_open.append(r)
	r.start(RommApi._finished.bind(get_instance_id()))


## Nothing is on its way.
func is_idle() -> bool:
	return _open.is_empty()


## Static, as the node may be gone: then it has ended them all itself.
static func _finished(r: RommRequest, id: int) -> void:
	var api := instance_from_id(id) as RommApi
	if api and r in api._open:
		api._open.erase(r)
		r.finish()
		_hand(r.done, r.how, r.what)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for r in _open:
			r.finish(true)
		_open.clear()


## "ok", or "no" when the answer says why not.
static func outcome(code: int, with_key: bool) -> String:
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
	return {"token": json.access_token, "id": str(whole(json.get("id"))) if whole(json.get("id")) > 0 else "", "scopes": scopes if scopes is Array else [], "device": StoreFiles.text(json, "device_id").left(64)}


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
