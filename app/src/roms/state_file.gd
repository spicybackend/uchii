class_name StateFile
## Tells whether a state of RetroArch is all there. It writes them in place, so
## a full drive, or an end in the middle, leaves half of one behind.

## "#RZIPv", its version and "#": a packed state, which is the usual kind.
const PACKED := "235a5249"
const HEAD := 20
## In front of the parts of one that is not packed.
const PLAIN := "RASTATE"


static func is_whole(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.READ) if FileAccess.file_exists(path) else null
	if f == null or f.get_length() == 0:
		return false
	var start := f.get_buffer(8)
	if start.slice(0, 6) == "#RZIPv".to_ascii_buffer():
		return _is_packed_whole(f)
	if start.slice(0, 7) == PLAIN.to_ascii_buffer():
		return _is_plain_whole(f)
	# Older versions wrote only what the core gave them. Nothing in there says
	# where it ends.
	return true


## The size it has unpacked is only written once the rest is. After that come
## pieces, each with its length first.
static func _is_packed_whole(f: FileAccess) -> bool:
	if f.get_length() < HEAD:
		return false
	var piece := f.get_32()
	var all := f.get_64()
	if piece == 0 or all <= 0:
		return false
	var pieces := 0
	while f.get_position() + 4 <= f.get_length():
		var long := f.get_32()
		if long == 0 or f.get_position() + long > f.get_length():
			return false
		f.seek(f.get_position() + long)
		pieces += 1
	return f.get_position() == f.get_length() and pieces == ceili(float(all) / piece)


## Parts with a name and a length, filled up to eight bytes. The last is "END ".
static func _is_plain_whole(f: FileAccess) -> bool:
	while f.get_position() + 8 <= f.get_length():
		var name_ := f.get_buffer(4).get_string_from_ascii()
		var long := f.get_32()
		if name_ == "END ":
			return true
		@warning_ignore("integer_division")
		f.seek(mini(f.get_position() + (long + 7) / 8 * 8, f.get_length()))
	return false
