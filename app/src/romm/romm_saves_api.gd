class_name RommSavesApi
extends RommApi
## What Uchii asks a RomM server about saves. `done` gets how it went, see
## RommAsk, and what came of it.

## The first with a history of saves, and branches for a second version.
const NEEDS := [5, 5]
## A game rarely has more than a few of them.
const MOST_ANSWER := 16 << 20

## The clock of the server when it answered last, 0 before that.
var now_there := 0
## For everything of one question.
var patience_all := 120.0


## A version nobody can read is one somebody built.
static func is_enough(version: String) -> bool:
	var parts := version.trim_prefix("v").split(".")
	if not parts[0].is_valid_int():
		return true
	var minor := int(parts[1]) if parts.size() > 1 else 0
	return int(parts[0]) > NEEDS[0] or (int(parts[0]) == NEEDS[0] and minor >= NEEDS[1])


static func may(scopes: Array) -> bool:
	return SAVE_SCOPES.all(func(s: String) -> bool: return s in scopes)


## The player's own channels on these files, as `[SaveChannel]`.
func channels(files: Array, done: Callable) -> void:
	_question(HTTPClient.METHOD_GET, "/api/channels?" + "&".join(files.map(func(n: int) -> String: return "rom_file_id=%d" % n)), "", PackedByteArray(), SaveChannel.read, done)


func new_channel(file_: int, label: String, done: Callable) -> void:
	_question(HTTPClient.METHOD_POST, "/api/channels", "application/json", JSON.stringify({"rom_file_id": file_, "label": label}).to_utf8_buffer(), SaveChannel.read_one, done)


## `form` as the function of that name makes it.
func push(form_: PackedByteArray, edge: String, done: Callable) -> void:
	_question(HTTPClient.METHOD_POST, "/api/snapshots", "multipart/form-data; boundary=" + edge, form_, RommSavesApi._pushed, done)


## `parts`: `[name in the form, name of the file, bytes]` each. For a worker, as
## it can get large.
static func form(manifest: Dictionary, parts: Array, edge: String) -> PackedByteArray:
	var out := ("--%s\r\nContent-Disposition: form-data; name=\"manifest\"\r\n\r\n%s\r\n" % [edge, JSON.stringify(manifest)]).to_utf8_buffer()
	for p: Array in parts:
		out.append_array(("--%s\r\nContent-Disposition: form-data; name=\"%s\"; filename=\"%s\"\r\nContent-Type: application/octet-stream\r\n\r\n" % [edge, p[0], String(p[1]).replace("\"", "_")]).to_utf8_buffer())
		out.append_array(p[2])
		out.append_array("\r\n".to_utf8_buffer())
	out.append_array(("--%s--\r\n" % edge).to_utf8_buffer())
	return out


## `[snapshot, branch]`: the second is ours when the first is what the server
## went on to.
static func _pushed(j: Variant) -> Variant:
	if j is Dictionary and j.get("hardcore_downgrade") == true:
		return [null, null]
	if j is Dictionary and j.has("branch"):
		var both := [SaveSnap.from(j.get("current")), SaveSnap.from(j.branch)]
		return both if both[1] != null else null
	var one := SaveSnap.from(j)
	return [one, null] if one else null


## Kept there until somebody lets it go.
func pin(id: int, done: Callable) -> void:
	_question(HTTPClient.METHOD_PATCH, "/api/snapshots/%d" % id, "application/json", "{\"is_pinned\": true}".to_utf8_buffer(), func(j: Variant) -> Variant: return SaveSnap.from(j), done)


## Fetches one of the "saves" or "states" into a file.
## `sum`: their MD5, or "" when it is not known.
func content(kind: String, id: int, bytes: int, sum: String, into: String, done: Callable) -> void:
	for f: String in [into, into + ".json"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)
	DirAccess.make_dir_recursive_absolute(into.get_base_dir())
	var r: RommFile = file([0, "", bytes, sum], into, into + ".json", done, "/api/%s/%d/content" % [kind, id])
	r.patience_all = patience_all


## The bytes of a state's picture.
func shot(id: int, done: Callable) -> void:
	_ask(HTTPClient.METHOD_GET, Accounts.read("romm", "address"), "/api/screenshots/%d/content" % id, Accounts.read("romm", "token"), null, Callable(), done, 8 << 20)


## Ends all that is on its way, soon. Each still answers.
func stop() -> void:
	for r in _open:
		r.stop()


func _question(method: int, path: String, kind: String, raw: PackedByteArray, read: Callable, done: Callable) -> void:
	if not Accounts.has("romm"):
		done.call("offline", null)
		return
	var r := RommAsk.new()
	r.method = method as HTTPClient.Method
	r.address = _real(Accounts.read("romm", "address"))
	r.path = path
	r.headers = headers(Accounts.read("romm", "token"))
	r.with_key = true
	if kind != "":
		r.headers.append("Content-Type: " + kind)
	r.raw = raw
	r.patience = patience
	r.patience_all = patience_all
	r.most = MOST_ANSWER
	r.read = read
	# It must not hold on to itself.
	var asked: WeakRef = weakref(r)
	r.done = func(how: String, what: Variant) -> void:
		if asked.get_ref().date > 0:
			now_there = asked.get_ref().date
		done.call(how, what)
	_begin(r)
