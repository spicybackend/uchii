class_name CoverShape
## Whether the page of a system shows its covers as square tiles, or whole and
## in the shape its boxes had. The player chooses for each system.

const PREF := "roms/whole_covers"
## How wide the box is for its height. Measured from libretro's covers, except
## for Switch, which has none there.
const BOX := {
	"nes": 0.73, "snes": 1.41, "n64": 1.4, "gb": 1.0, "gbc": 1.0, "gba": 1.0, "nds": 1.11, "n3ds": 1.13,
	"gc": 0.71, "wii": 0.71, "wiiu": 0.71, "switch": 0.62, "psx": 1.0, "ps2": 0.71, "ps3": 0.87, "psp": 0.58,
	"mastersystem": 0.71, "megadrive": 0.71, "segacd": 0.71, "sega32x": 0.71, "gamegear": 0.73, "saturn": 0.62, "dreamcast": 1.0,
	"neogeo": 0.71, "arcade": 0.71, "mame": 0.71,
}
## So many covers say more than the table: boxes in Japan often had another
## shape than those in Europe and America.
const ENOUGH := 5
const LOOK_AT := 60


static func is_whole(system: String) -> bool:
	return Prefs.read(PREF).has(system)


static func flip(system: String) -> void:
	var all: Array = Prefs.read(PREF).duplicate()
	if all.has(system):
		all.erase(system)
	else:
		all.append(system)
	Prefs.write(PREF, all)


static func in_words(system: String) -> String:
	return "Whole" if is_whole(system) else "Square"


## Width for height of the places on the page: what most covers here have.
static func of(system: String, games: Array[Game]) -> float:
	var all := []
	for g in games:
		if all.size() < LOOK_AT and g.cover.get_extension() == "webp":
			var px := size_of(g.cover)
			if px.x > 0 and px.y > 0:
				all.append(px.x / float(px.y))
	var out: float = BOX.get(system, 1.0)
	if all.size() >= ENOUGH:
		all.sort()
		@warning_ignore("integer_division")
		out = all[all.size() / 2]
	return clampf(out, 0.5, 1.6)


## The size of a WebP picture from the first bytes of its file, or zero.
static func size_of(file: String) -> Vector2i:
	var f := FileAccess.open(file, FileAccess.READ) if FileAccess.file_exists(file) else null
	var b := f.get_buffer(30) if f else PackedByteArray()
	if b.size() < 30 or b.slice(8, 12).get_string_from_ascii() != "WEBP":
		return Vector2i.ZERO
	match b.slice(12, 16).get_string_from_ascii():
		"VP8 ": return Vector2i(b.decode_u16(26) & 0x3FFF, b.decode_u16(28) & 0x3FFF)
		"VP8L": return Vector2i((b.decode_u32(21) & 0x3FFF) + 1, ((b.decode_u32(21) >> 14) & 0x3FFF) + 1)
		"VP8X": return Vector2i((b.decode_u32(24) & 0xFFFFFF) + 1, (b.decode_u32(26) >> 8) + 1)
	return Vector2i.ZERO
