class_name RomSniff
## Tells the system of a file by a few bytes inside it. "" when it does not
## say, which includes compressed discs (chd, cso, gcz) and 7z.
##
## Where the bytes are: RetroArch's tasks/task_database_cue.c (its table of
## magic numbers), Dolphin's DiscIO/Volume.cpp, PPSSPP's Core/Loaders.cpp for
## "PSP GAME" and PCSX2's CDVD.cpp for BOOT and BOOT2 in SYSTEM.CNF.

const GAMECUBE := 0xC2339F3D
const WII := 0x5D1C9EA3
## Where a disc's first bytes are: plain, in wbfs, and in rvz or wia.
const DISC_STARTS: Array[int] = [0, 0x200, 0x58]
const SECTOR := 2048
const RAW_SECTOR := 2352


static func system_of(path: String) -> String:
	match path.get_extension().to_lower():
		"zip": return _in_zip(path)
		"m3u", "cue":
			var parts := RomFiles.parts_of(path)
			return system_of(parts[0]) if not parts.is_empty() and parts[0].get_extension().to_lower() != "m3u" else ""
		"ccd": return _by_bytes(path.get_basename() + ".img")
		"mds": return _by_bytes(path.get_basename() + ".mdf")
		"chd", "7z", "cso", "zso", "gcz", "pbp": return ""
	return _by_bytes(path)


## The number of a PlayStation 2 disc as it says it itself, "SLES_123.45", or ""
## when it does not, which includes all that are packed.
static func disc_of(path: String) -> String:
	match path.get_extension().to_lower():
		"m3u":
			var parts := RomFiles.parts_of(path)
			return disc_of(parts[0]) if not parts.is_empty() and parts[0].get_extension().to_lower() != "m3u" else ""
		"chd", "cso", "zso", "gz", "zip", "7z": return ""
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < RAW_SECTOR * 17:
		return ""
	var head := f.get_buffer(16)
	var raw := _is_raw(head)
	var m := RegEx.create_from_string("BOOT2\\s*=\\s*CDROM0?:[^\\r\\n]*?([A-Z]{4}[_-][0-9]{3}\\.?[0-9]{2})").search(_cnf(f, RAW_SECTOR if raw else SECTOR, (24 if head[15] == 2 else 16) if raw else 0))
	return m.get_string(1) if m else ""


static func _is_raw(head: PackedByteArray) -> bool:
	return head[0] == 0 and head.slice(1, 11).count(0xFF) == 10 and head[11] == 0


static func _by_bytes(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 0x200:
		return ""
	f.big_endian = true
	for start in DISC_STARTS:
		f.seek(start + 0x18)
		if f.get_32() == WII:
			return "wii"
		if f.get_32() == GAMECUBE:
			return "gc"
	# A raw copy of a CD has 16 or 24 bytes before the content of each sector.
	f.seek(0)
	var head := f.get_buffer(0x110)
	var raw := _is_raw(head)
	var skip := (24 if head[15] == 2 else 16) if raw else 0
	var first := _text(head, skip, 15)
	if first == "SEGA SEGASATURN":
		return "saturn"
	if first == "SEGA SEGAKATANA":
		return "dreamcast"
	if first.begins_with("SEGADISCSYSTEM"):
		return "segacd"
	if not raw and _text(head, 0x100, 8) == "SEGA 32X":
		return "sega32x"
	if not raw and _text(head, 0x100, 5).contains("SEGA"):
		return "megadrive"
	return _iso(f, RAW_SECTOR if raw else SECTOR, skip)


## The first volume of an ISO 9660 disc is described in sector 16.
static func _iso(f: FileAccess, sector: int, skip: int) -> String:
	var about := _sector(f, 16, sector, skip)
	if _text(about, 1, 5) != "CD001":
		return ""
	var system := _text(about, 8, 32)
	if system.begins_with("PSP GAME") or system.begins_with("\"PSP GAME\""):
		return "psp"
	if system.begins_with("PS3"):
		return "ps3"
	if not system.begins_with("PLAYSTATION") and system.strip_edges() != "":
		return ""
	var text := _cnf(f, sector, skip)
	return "ps2" if text.contains("BOOT2") else "psx" if text.contains("BOOT") else ""


## What SYSTEM.CNF on a disc of a PlayStation says, in capitals.
static func _cnf(f: FileAccess, sector: int, skip: int) -> String:
	var about := _sector(f, 16, sector, skip)
	if _text(about, 1, 5) != "CD001":
		return ""
	# The record of the main folder is at 156: where it starts and its size.
	var at := about.decode_u32(156 + 2)
	var size := mini(about.decode_u32(156 + 10), SECTOR * 8)
	for i in ceili(size / float(SECTOR)):
		var folder := _sector(f, at + i, sector, skip)
		var p := 0
		while p < folder.size() - 34 and folder[p] >= 34:
			if _text(folder, p + 33, folder[p + 32]).to_upper().begins_with("SYSTEM.CNF"):
				return _text(_sector(f, folder.decode_u32(p + 2), sector, skip), 0, 512).to_upper()
			p += folder[p]
	return ""


static func _sector(f: FileAccess, n: int, sector: int, skip: int) -> PackedByteArray:
	var from := n * sector + skip
	if from + SECTOR > f.get_length():
		var none := PackedByteArray()
		none.resize(SECTOR)
		return none
	f.seek(from)
	return f.get_buffer(SECTOR)


static func _text(bytes: PackedByteArray, from: int, length: int) -> String:
	return bytes.slice(from, from + length).get_string_from_ascii()


## By the types of the files in it. "?" for a zip that may hold a game, but
## does not say of which system.
static func _in_zip(path: String) -> String:
	var z := ZIPReader.new()
	if z.open(path) != OK:
		return ""
	var found := ""
	for name in z.get_files():
		var ext := name.get_extension().to_lower()
		var system := RomSystems.by_type(ext)
		if system != "":
			found = system
			break
		if ext in RomSystems.SHARED and ext != "zip" and ext != "7z":
			found = "?"
	z.close()
	return found
