class_name RommFile
extends RommRequest
## Fetches one file from a RomM server and writes it piece by piece, so that a
## large one needs no more memory than a small one. If a part of it is here
## already, only the rest is asked for.
##
## Besides what RommApi knows, `how` can be
## "stopped"     we ended it, and what is here stays
## "changed"     the server has another file by now
## "gone"        the server has no such file
## "wrong"       all of it came, but it is not what the server knows
## "full"        it could not be written to its end
## "unwritable"  it could not be written at all

## So much is read and written at once.
const PIECE := 1 << 18
const MD5_OF_NOTHING := "d41d8cd98f00b204e9800998ecf8427e"
const PACKED: Array[String] = ["zip", "7z", "rar", "tar", "gz", "tgz", "bz2", "xz", "zst"]
## How files begin that have others in them.
const PACKED_STARTS: Array[String] = ["504b0304", "377abcaf271c", "526172211a", "1f8b08", "425a68", "fd377a585a00", "28b52ffd"]

## Where it goes, and where to note which file a part of it belongs to.
var into := ""
var note := ""
## How large it has to be, and its MD5 as the server knows it.
var size := 0
var sum := ""
## How much of it is here, also while it still comes.
var got := 0
## The MD5 of the file that is here now, once it is whole.
var md5 := ""

var _hash: HashingContext


func _work(client: HTTPClient) -> void:
	how = _fetch_file(client)
	if _stop and how != "ok":
		how = "stopped"


func _fetch_file(client: HTTPClient) -> String:
	_start_over()
	var known := _read_note()
	if FileAccess.file_exists(into) and not (known.get("size") == float(size) and known.get("sum") == sum and FileAccess.get_size(into) <= size):
		DirAccess.remove_absolute(into)
	var f := FileAccess.open(into, FileAccess.READ_WRITE if FileAccess.file_exists(into) else FileAccess.WRITE_READ)
	if f == null:
		return "unwritable"
	# What came last time counts for the MD5 too.
	while got < f.get_length():
		var piece := f.get_buffer(PIECE)
		if _stop or piece.is_empty():
			return "unwritable"
		_hash.update(piece)
		got += piece.size()
	if got < size:
		var problem := _fill(client, f, StoreFiles.text(known, "tag"))
		if problem != "":
			return problem
	f.close()
	if FileAccess.get_size(into) != size:
		return "full"
	md5 = _hash.finish().hex_encode()
	if _can_compare() and md5 != sum.to_lower():
		return "wrong"
	return _reach_disk()


func _start_over() -> void:
	_hash = HashingContext.new()
	_hash.start(HashingContext.HASH_MD5)
	got = 0


func _read_note() -> Dictionary:
	var j: Variant = StoreFiles.parse(FileAccess.get_file_as_string(note)) if FileAccess.file_exists(note) else null
	return j if j is Dictionary else {}


## Writes what the server sends behind what is here. "" when all of it came.
## `tag` is what the server called this version of the file.
func _fill(client: HTTPClient, f: FileAccess, tag: String) -> String:
	var with := headers.duplicate()
	if got > 0:
		with.append("Range: bytes=%d-" % got)
		if tag != "":
			# If it has another file by now it sends that one, from its start.
			with.append("If-Range: " + tag)
	client.read_chunk_size = PIECE
	var problem := _ask(client, with, Time.get_ticks_msec() + int(patience_all * 1000))
	if problem != "":
		return problem
	var said := {}
	for h in client.get_response_headers():
		said[h.get_slice(":", 0).to_lower()] = h.substr(h.find(":") + 1).strip_edges()
	problem = _judge(client.get_response_code(), said)
	if problem != "":
		return problem
	if client.get_response_code() == 200:
		f.resize(0)
		_start_over()
	var length := client.get_response_body_length()
	if length >= 0 and length != size - got:
		return "changed"
	tag = said.get("etag", "")
	var n := FileAccess.open(note, FileAccess.WRITE)
	if n == null:
		return "unwritable"
	# A weak one, W/"...", is not good enough to put two parts together.
	n.store_string(JSON.stringify({"size": size, "sum": sum, "tag": tag if tag.begins_with("\"") else ""}))
	n.close()
	f.seek(got)
	return _pour(client, f)


## "" when the answer is the file, or the part that is missing here.
func _judge(code: int, said: Dictionary) -> String:
	match code:
		200:
			# A page to sign in, from something in front of the server.
			return "gate" if String(said.get("content-type", "")).begins_with("text/html") else ""
		206:
			return "" if got > 0 and said.get("content-range", "") == "bytes %d-%d/%d" % [got, size - 1, size] else "changed"
		404, 410: return "gone"
		416: return "changed"
	var answer := RommApi.outcome(code, with_key)
	return "other" if answer in ["ok", "no"] else answer


func _pour(client: HTTPClient, f: FileAccess) -> String:
	var last := Time.get_ticks_msec()
	while client.get_status() == HTTPClient.STATUS_BODY and not _stop:
		client.poll()
		var piece := client.read_response_body_chunk() if client.get_status() == HTTPClient.STATUS_BODY else PackedByteArray()
		if piece.is_empty():
			if Time.get_ticks_msec() - last > patience * 1000:
				return "offline"
			OS.delay_msec(1)
			continue
		last = Time.get_ticks_msec()
		if got + piece.size() > size:
			return "changed"
		if not _store(f, piece):
			return "full"
		_hash.update(piece)
		got += piece.size()
	return "" if got == size else "offline"


func _store(f: FileAccess, piece: PackedByteArray) -> bool:
	return f.store_buffer(piece)


## RomM's MD5 of something packed is that of what is inside, and of a file it
## could not read that of nothing.
func _can_compare() -> bool:
	if sum.length() != 32 or not sum.is_valid_hex_number() or (sum == MD5_OF_NOTHING and size > 0):
		return false
	var f := FileAccess.open(into, FileAccess.READ)
	return f != null and not is_packed(into, f.get_buffer(262))


static func is_packed(name_: String, head: PackedByteArray) -> bool:
	if name_.get_extension().to_lower() in PACKED:
		return true
	var start := head.slice(0, 6).hex_encode()
	return PACKED_STARTS.any(func(s: String) -> bool: return start.begins_with(s)) or head.slice(257, 262).get_string_from_ascii() == "ustar"


## The battery can run out right after this, and the file must be whole then
## too. On a slow card it takes a while.
func _reach_disk() -> String:
	if OS.get_name() == "Linux":
		var pid := OS.create_process("sync", ["--", ProjectSettings.globalize_path(into)])
		while pid > 0 and OS.is_process_running(pid):
			if _stop:
				return "stopped"
			OS.delay_msec(5)
	return "ok"
