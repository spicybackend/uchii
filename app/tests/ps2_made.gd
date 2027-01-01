extends RefCounted
## Made-up discs, saves and memory cards of a PlayStation 2, for the checks.

const A := "SLES-00001"
const B := "SLUS-20002"
const FOLDER_A := "BESLES-00001GAME"
const FOLDER_B := "BASLUS-20002SAVE"


static func game(path: String) -> Game:
	var g := Game.new()
	g.store = "rom"
	g.system = "ps2"
	g.path = path
	g.id = path.md5_text()
	g.title = path.get_file().get_basename()
	return g


## A disc with nothing on it but the file that says what to start.
static func disc(serial: String, size := 40960) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(maxi(size, 20 * 2048))
	var put := func(at: int, bytes: PackedByteArray) -> void:
		for i in bytes.size():
			out[at + i] = bytes[i]
	var about := 16 * 2048
	put.call(about + 1, "CD001".to_ascii_buffer())
	put.call(about + 8, "PLAYSTATION".to_ascii_buffer())
	out.encode_u32(about + 156 + 2, 18)
	out.encode_u32(about + 156 + 10, 2048)
	var record := 18 * 2048
	out[record] = 46
	out.encode_u32(record + 2, 19)
	out[record + 32] = 12
	put.call(record + 33, "SYSTEM.CNF;1".to_ascii_buffer())
	put.call(19 * 2048, ("BOOT2 = cdrom0:\\%s;1\r\nVER = 1.00\r\n" % (serial.replace("-", "_").left(8) + "." + serial.right(2))).to_ascii_buffer())
	return out


static func entry(name_: String, mode: int, long: int, hour := 12) -> PackedByteArray:
	var e := PackedByteArray()
	e.resize(512)
	e.encode_u16(0, mode)
	e.encode_u32(4, long)
	for at: int in [8, 0x18]:
		e[at + 1] = 30
		e[at + 3] = hour
		e[at + 4] = 5
		e[at + 5] = 6
		e.encode_u16(at + 6, 2026)
	var raw := name_.to_ascii_buffer()
	for i in raw.size():
		e[0x40 + i] = raw[i]
	return e


## `folders`: `{ name: { file: content } }`. `hour`: when it was saved.
static func pack(folders: Dictionary, hour := 12) -> PackedByteArray:
	var out := []
	for f: String in folders:
		var files := []
		for n: String in folders[f]:
			var data: PackedByteArray = folders[f][n].to_utf8_buffer()
			files.append([entry(n, 0x8497, data.size(), hour), data])
		out.append({"entry": entry(f, 0x8427, files.size() + 2, hour), "self": entry(".", 0x8427, 0, hour), "parent": entry("..", 0x8427, 0, hour), "files": files})
	return Ps2Pack.write(out)


## `packs`: `{ number of the disc: pack }`, put on in this order.
static func card(packs: Dictionary) -> PackedByteArray:
	var raw := Ps2Image.fresh()
	for serial: String in packs:
		var i := Ps2Image.read(raw)
		i.replace(serial, packs[serial])
		raw = i.bytes()
	return raw


static func one(text: String, hour := 12) -> PackedByteArray:
	return pack({FOLDER_A: {"icon.sys": "icon", "save": text}}, hour)


static func other(text := "other game") -> PackedByteArray:
	return pack({FOLDER_B: {"data": text.repeat(300)}})
