class_name RommSendApi
extends RommApi
## What Uchii asks a RomM server while it sends games there. `done` gets how it
## went, see RommPiece, and what came of it. Nothing here can replace a file on
## the server: it refuses a name it has already.

## Putting together a game of many GB takes the server a while, and it says
## nothing until it is done.
const FOR_WHOLE := 900.0
const FOR_PIECE := 900.0
## A slow connection still has the end of a piece to send when all of it is
## handed over.
const FOR_ANSWER := 120.0


static func may(scopes: Array) -> bool:
	return "roms.write" in scopes


## `[number of the system there]`, or empty when the server does not have it.
## The one with the most games, should there be two.
static func read_place(json: Variant, system: String) -> Variant:
	if not json is Array:
		return null
	var best := []
	for p: Variant in json:
		if p is Dictionary and RommApi.whole(p.get("id")) > 0 and RommSystems.of(StoreFiles.text(p, "slug"), StoreFiles.text(p, "fs_slug")) == system:
			var one := [RommApi.whole(p.get("rom_count")), -RommApi.whole(p.id)]
			if best.is_empty() or one > best:
				best = one
	return [-best[1]] if not best.is_empty() else []


func place(system: String, done: Callable) -> void:
	platforms(func(json: Variant) -> Variant: return RommSendApi.read_place(json, system), done)


## A folder for a system the server does not have yet. RomM knows all our names.
func add_system(system: String, done: Callable) -> void:
	_send(HTTPClient.METHOD_POST, "/api/platforms", {"fs_slug": system}, [], done)


## Begins a file. `game`: the number of the game it belongs to, or 0 for a new
## one. The name goes in the body, as a header takes no other letters.
func begin(place_: int, game: int, path: String, bytes: int, pieces: int, done: Callable) -> void:
	var target := {"filename": path.get_file()}
	if game > 0:
		target.merge({"rom_id": game, "folder": path.get_base_dir()})
	_send(HTTPClient.METHOD_POST, "/api/roms/upload/start", target, ["x-upload-platform: %d" % place_, "x-upload-filename: game", "x-upload-total-size: %d" % bytes, "x-upload-total-chunks: %d" % pieces], done)


func piece(id: String, n: int, path: String, from: int, count: int, done: Callable) -> RommPiece:
	var r := _new(HTTPClient.METHOD_PUT, "/api/roms/upload/" + id, done)
	r.headers.append("x-chunk-index: %d" % n)
	r.headers.append("Content-Type: application/octet-stream")
	r.file = path
	r.from = from
	r.count = count
	r.patience_all = FOR_PIECE
	r.patience_answer = maxf(patience, FOR_ANSWER)
	_begin(r)
	return r


## All pieces are there: now it becomes a file.
func finish(id: String, done: Callable) -> void:
	_send(HTTPClient.METHOD_POST, "/api/roms/upload/%s/complete" % id, {}, [], done, FOR_WHOLE)


func cancel(id: String) -> void:
	if is_id(id):
		_send(HTTPClient.METHOD_POST, "/api/roms/upload/%s/cancel" % id, {}, [], Callable(), 0.0, true)


## RomM only shows a file once it has looked for new ones.
func scan(places: Array, done: Callable) -> void:
	_send(HTTPClient.METHOD_POST, "/api/tasks/scan", {"platforms": places, "type": "quick"}, [], done)


## It becomes part of an address.
static func is_id(text: Variant) -> bool:
	return text is String and RegEx.create_from_string("^[0-9a-fA-F-]{8,64}\\z").search(text) != null


## Ends all that is on its way, soon. Each still answers. Only a cancel goes on,
## or the server would keep the pieces it has.
func stop() -> void:
	for r in _open:
		if not (r as RommPiece).stays:
			r.stop()


func _new(method: HTTPClient.Method, path: String, done: Callable) -> RommPiece:
	var r := RommPiece.new()
	r.method = method
	r.address = _real(Accounts.read("romm", "address"))
	r.path = path
	r.headers = headers(Accounts.read("romm", "token"))
	r.with_key = true
	r.patience = patience
	r.most = SMALL
	r.done = done
	return r


func _send(method: HTTPClient.Method, path: String, body: Dictionary, more: Array, done: Callable, wait := 0.0, stays := false) -> void:
	var r := _new(method, path, done)
	r.stays = stays
	r.headers.append_array(PackedStringArray(["Content-Type: application/json"] + more))
	r.raw = JSON.stringify(body).to_utf8_buffer()
	if wait > 0.0:
		r.patience = wait
		r.patience_all = wait
	_begin(r)
