class_name SendJob
extends RefCounted
## One game on its way to the player's RomM server, and how far it is. It is
## kept, so that it goes on after Uchii was closed or the connection was gone.

const FILE := "user://romm/sending.json"
## The one that is sent now, as it changes much more often than the others.
const NOW := "user://romm/sending_now.json"
const FORMAT := 1
## So much goes in one piece. What stands in front of a server often takes only
## 1 MB at once, so after a refusal it is a little less than that.
const PIECE := 8 << 20
const SMALL_PIECE := 900000

## Which game: as the library calls it, and where it is.
var key := ""
var system := ""
var path := ""
var title := ""
## See SendPack.
var files: Array = []
## `{ path below its folder: true }` of the files that are there.
var sent := {}
## The number of the game there, once RomM shows it.
var number := 0
## All that can be sent now is there, and RomM has to look for it.
var is_landed := false
## The file on its way: its number at the server, the next piece, how large
## one is, and whether the server was told that all are there.
var upload := ""
var next := 0
var piece := PIECE
var is_ending := false

## The player was told that RomM has to look first.
var is_told := false

## Not kept. How often more of it was sent, and how long RomM had to find it, in
## milliseconds.
var rounds := 0
var waited := 0


static func of(g: Game) -> SendJob:
	var j := SendJob.new()
	j.key = g.key()
	j.system = g.system
	j.path = g.path
	j.title = g.plain_title()
	j.files = [[g.path.get_file(), g.path, maxi(0, FileAccess.get_size(g.path) if FileAccess.file_exists(g.path) else 0), 0]]
	return j


func size() -> int:
	return SendPack.bytes_of(files)


## All of its files are there. After the first one RomM has to look, so
## `is_landed` can be true before that.
func is_sent() -> bool:
	return files.all(func(f: Array) -> bool: return sent.has(f[0]))


## The file on its way begins again.
func start_file_over() -> void:
	upload = ""
	next = 0
	is_ending = false


## Bytes that are there.
func done() -> int:
	var out := 0
	var is_next := true
	for f: Array in files:
		if sent.has(f[0]):
			out += int(f[2])
		elif is_next:
			is_next = false
			out += mini(int(f[2]), next * length_of(int(f[2])))
	return out


## RomM wants pieces of the same size, except for the last.
func pieces_of(bytes: int) -> int:
	return ceili(float(bytes) / piece)


func length_of(bytes: int) -> int:
	return ceili(float(bytes) / pieces_of(bytes))


func record() -> Dictionary:
	return {"key": key, "system": system, "path": path, "title": title, "files": files, "sent": sent, "number": number, "landed": is_landed, "upload": upload, "next": next, "piece": piece, "ending": is_ending, "told": is_told}


static func from(r: Variant) -> SendJob:
	if not r is Dictionary or not ["key", "system", "path", "title", "upload"].all(func(k: String) -> bool: return r.get(k) is String) or not RomSystems.ALL.has(r.system) or not r.path.is_absolute_path() \
			or not r.get("sent") is Dictionary or not r.get("files") is Array or r.files.is_empty() or not r.files.all(func(f: Variant) -> bool: return f is Array and f.size() == 4 and f[0] is String and f[1] is String and f[2] is float and f[3] is float):
		return null
	var j := SendJob.new()
	for k: String in ["key", "system", "path", "title", "sent"]:
		j.set(k, r[k])
	j.files = r.files.map(func(f: Array) -> Array: return [f[0], f[1], int(f[2]), int(f[3])])
	j.number = RommApi.whole(r.get("number"))
	j.is_landed = r.get("landed") == true
	j.is_told = r.get("told") == true
	j.piece = SMALL_PIECE if RommApi.whole(r.get("piece")) == SMALL_PIECE else PIECE
	if RommSendApi.is_id(r.upload):
		j.upload = r.upload
		j.next = maxi(0, RommApi.whole(r.get("next")))
		j.is_ending = r.get("ending") == true
	return j


## Those for the server at `address`. For another one they mean nothing.
static func read_all(address: String) -> Array[SendJob]:
	var out: Array[SendJob] = []
	var games: Variant = _read(FILE, address).get("games")
	var now := from(_read(NOW, address).get("game"))
	for r: Variant in games if games is Array else []:
		var one := from(r)
		if one:
			out.append(now if now and now.key == one.key else one)
	return out


static func _read(file: String, address: String) -> Dictionary:
	var at := SafeFile.find(file)
	var j: Variant = StoreFiles.parse(FileAccess.get_file_as_string(at)) if FileAccess.file_exists(at) else null
	return j if j is Dictionary and j.get("format") == float(FORMAT) and j.get("server") == address else {}


static func keep_all(address: String, jobs: Array[SendJob]) -> void:
	if not jobs.is_empty() and not SafeFile.write_text(FILE, JSON.stringify({"format": FORMAT, "server": address, "games": jobs.map(func(j: SendJob) -> Dictionary: return j.record())})):
		return
	# What it says is in the queue now, or about a game that is not in it.
	for f: String in [NOW] if not jobs.is_empty() else [NOW, FILE]:
		# One that was being written must not come back in its place.
		for one: String in [f + SafeFile.PART, f]:
			if FileAccess.file_exists(one):
				DirAccess.remove_absolute(one)
		# With both gone there is nothing left that must not be written over.
		SafeFile.mend(f)


static func keep_now(address: String, j: SendJob) -> void:
	SafeFile.write_text(NOW, JSON.stringify({"format": FORMAT, "server": address, "game": j.record()}))
