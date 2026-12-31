class_name RommPiece
extends RommRequest
## A question about sending a game, or one piece of its file. The piece is read
## on the thread, so a game of many GB needs no more memory than one piece.
##
## Besides what RommApi knows, `how` can be
## "exists"  the server has a file of that name, or is busy with that already
## "denied"  it does not take this
## "gone"    it knows nothing of this upload any more
## "rights"  the key may not do this
## "large"   more at once than the server takes
## "here"    the file here could not be read

const CODES := {200: "ok", 201: "ok", 202: "ok", 204: "ok", 400: "no", 409: "no", 401: "refused", 403: "rights", 404: "gone", 413: "large", 422: "denied"}

## Set for a piece: which part of which file.
var file := ""
var from := 0
var count := 0
## RommSendApi.stop does not end it.
var stays := false


func _outcome(answered: int) -> String:
	return CODES.get(answered, super(answered))


func _work(client: HTTPClient) -> void:
	if count > 0:
		var f := FileAccess.open(file, FileAccess.READ)
		if f:
			f.seek(from)
			raw = f.get_buffer(count)
		if raw.size() != count:
			how = "here"
			return
	var bytes := PackedByteArray()
	how = _fetch(client, bytes)
	raw = PackedByteArray()
	if how not in ["ok", "no"]:
		return
	var json: Variant = StoreFiles.parse(bytes.get_string_from_utf8())
	if how == "ok":
		# A login page in front of the server says yes to everything.
		what = json if json != null else true
		if code != 204 and json == null and not bytes.is_empty():
			how = "gate"
	else:
		var why: Variant = json.get("detail") if json is Dictionary else null
		how = "exists" if code == 409 or (why is String and why.contains("already exists")) else "denied"
