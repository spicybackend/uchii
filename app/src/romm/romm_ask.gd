class_name RommAsk
extends RommRequest
## A question about saves. Here an answer that is no yes says something too,
## so besides what RommApi knows, `how` can be
## "clash"    the server went on without us. `what` says to where
## "missing"  it needs something we did not send
## "gone"     it has no such game, channel or snapshot
## "rights"   the key may not do this
## "large"    more than the server takes

const CODES := {200: "ok", 201: "ok", 204: "ok", 400: "no", 409: "no", 401: "refused", 403: "rights", 404: "gone", 413: "large", 422: "other"}


func _outcome(answered: int) -> String:
	return CODES.get(answered, super(answered))


func _work(client: HTTPClient) -> void:
	var bytes := PackedByteArray()
	how = _fetch(client, bytes)
	date = _date(client.get_response_headers()) if code > 0 and client.get_status() != HTTPClient.STATUS_DISCONNECTED else 0
	if how not in ["ok", "no"]:
		return
	if code == 400:
		how = "missing"
		return
	var json: Variant = StoreFiles.parse(bytes.get_string_from_utf8())
	what = true if code == 204 else read.call(json) if read.is_valid() and json != null else null
	how = "broken" if what == null else "clash" if code == 409 else "ok"


## "Wed, 30 Dec 2026 05:56:30 GMT" as Unix time.
static func _date(headers_: PackedStringArray) -> int:
	for h in headers_:
		var m := RegEx.create_from_string("(?i)^date: *\\w+, (\\d\\d) (\\w{3}) (\\d{4}) (\\d\\d:\\d\\d:\\d\\d) GMT").search(h)
		var month := "JanFebMarAprMayJunJulAugSepOctNovDec".find(m.get_string(2)) if m else -1
		if month >= 0:
			@warning_ignore("integer_division")
			return int(Time.get_unix_time_from_datetime_string("%s-%02d-%sT%s" % [m.get_string(3), month / 3 + 1, m.get_string(1), m.get_string(4)]))
	return 0
