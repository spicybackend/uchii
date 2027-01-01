class_name Pcsx2Zip
## Reads what is in a state of PCSX2. It is a zip, but packed with Zstandard,
## which Godot's ZIPReader does not know. For a worker.

const MOST := 256 << 20
const MOST_FILES := 64
const PLAIN := 0
const DEFLATE := 8
const ZSTD := 93
## How its list begins, and the end of it.
const LIST := 0x02014b50
const OVER := 0x06054b50

var _path := ""
var _bytes: PackedByteArray
## `{ name: [how it is packed, from, packed size, size] }`
var _files := {}


## Null when it is not whole, or larger than any state.
static func open(path: String) -> Pcsx2Zip:
	var z := Pcsx2Zip.new()
	z._path = path
	var all: Variant = SafeFile.whole(path) if FileAccess.file_exists(path) else null
	z._bytes = all if all != null else PackedByteArray()
	return z if z._list() else null


func _list() -> bool:
	var end := _bytes.size() - 22
	if end < 0 or _bytes.decode_u32(end) != OVER:
		return false
	var at := _bytes.decode_u32(end + 16)
	var count := _bytes.decode_u16(end + 10)
	var all := 0
	if count == 0 or count > MOST_FILES:
		return false
	for i in count:
		if at + 46 > end or _bytes.decode_u32(at) != LIST:
			return false
		var long := _bytes.decode_u16(at + 28)
		var head := _bytes.decode_u32(at + 42)
		var size := _bytes.decode_u32(at + 24)
		if at + 46 + long > end or head + 30 > end:
			return false
		var from := head + 30 + _bytes.decode_u16(head + 26) + _bytes.decode_u16(head + 28)
		var packed := _bytes.decode_u32(at + 20)
		all += size
		if from + packed > end or all > MOST:
			return false
		_files[_bytes.slice(at + 46, at + 46 + long).get_string_from_utf8()] = [_bytes.decode_u16(at + 10), from, packed, size]
		at += 46 + long + _bytes.decode_u16(at + 30) + _bytes.decode_u16(at + 32)
	return _files.size() == count


## Null when it cannot be read.
func read(name_: String) -> Variant:
	if not _files.has(name_):
		return null
	var f: Array = _files[name_]
	var raw := _bytes.slice(f[1], f[1] + f[2])
	var out := raw
	match f[0]:
		PLAIN: pass
		ZSTD: out = raw.decompress(f[3], FileAccess.COMPRESSION_ZSTD) if f[3] > 0 else PackedByteArray()
		DEFLATE:
			var z := ZIPReader.new()
			if z.open(_path) != OK:
				return null
			out = z.read_file(name_)
			z.close()
		_: return null
	return out if out.size() == f[3] else null


## RomM knows a zip by what is in it, not by its own MD5. "" when something in
## it cannot be read.
func word() -> String:
	var files := {}
	for name_: String in _files:
		var data: Variant = read(name_)
		if data == null:
			return ""
		files[name_] = data
	return SaveUnit.hash_of_several(files)
