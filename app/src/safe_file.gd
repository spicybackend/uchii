class_name SafeFile
## Writes a file so that all of it is there or nothing: first under another
## name, and only a whole one gets its place. Otherwise a full drive leaves an
## empty picture behind that looks like one we have.

const PART := ".new"
## With less than this free it was the drive that is full, not something else.
const LITTLE := 1 << 20

## Told on the main thread when something could not be kept, and whether the
## drive is full.
static var failed := Callable()


## `private`: only this user may read it. Works on a worker too.
static func write(path: String, bytes: PackedByteArray, private := false) -> bool:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var part := path + PART
	var f := FileAccess.open(part, FileAccess.WRITE)
	if f and private and OS.get_name() != "Windows":
		# Closed to others before anything is in it.
		FileAccess.set_unix_permissions(part, FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER)
	var good := f != null and f.store_buffer(bytes)
	if f:
		f.close()
	# The last bytes only go out when it is closed, and nobody says if they did
	# not fit. So its size decides.
	good = good and FileAccess.get_size(part) == bytes.size() and DirAccess.rename_absolute(part, path) == OK
	if not good:
		if f:
			DirAccess.remove_absolute(part)
		if failed.is_valid():
			failed.call_deferred(is_full(path.get_base_dir(), bytes.size()))
	return good


static func write_text(path: String, text: String, private := false) -> bool:
	return write(path, text.to_utf8_buffer(), private)


## Versions before this left empty files when the drive was full. Those count
## as missing, so that they are fetched again.
static func is_there(path: String) -> bool:
	return FileAccess.file_exists(path) and FileAccess.get_size(path) > 0


## Less than `needs` is free there.
static func is_full(dir: String, needs: int) -> bool:
	var d := DirAccess.open(dir)
	return d != null and d.get_space_left() < needs + LITTLE
