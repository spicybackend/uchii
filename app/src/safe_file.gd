class_name SafeFile
## Writes a file so that all of it is there or nothing: first under another
## name, and only a whole one gets its place. Otherwise a full drive leaves an
## empty picture behind that looks like one we have.
##
## On Windows Godot takes the old file away before the new one gets its name. If
## Uchii ends right there, or a virus scanner holds the new file, only that one
## is left. It is whole then, so it stays, and `mend` gives it its name later.

const PART := ".new"
## With less than this free it was the drive that is full, not something else.
const LITTLE := 1 << 20
## How often a file gets another chance to take its place, and after how many
## milliseconds each.
const TRIES := 10
const PAUSE := 50

## Told on the main thread when something could not be kept, and whether the
## drive is full.
static var failed := Callable()
## Whether taking the place of a file is two steps here. The tests change it.
static var in_two_steps := OS.get_name() == "Windows"
## Stands in for the renaming in the tests.
static var stand_in := Callable()

## For what is noted here, and never held for longer than that takes.
static var _lock := Mutex.new()
## `{ path: Mutex }`: one for each file, as a file that is held must not stop
## those that write another one.
static var _locks := {}
## `{ path: true }` of files where whoever wanted to read them got nothing. What
## they have now is not what was in there, so it must not take its place.
static var _unread := {}


## `private`: only this user may read it. Works on a worker too.
static func write(path: String, bytes: PackedByteArray, private := false) -> bool:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	# What is only there under its other name must not be written over.
	if _is_in(_unread, path) or not _bring_back(path):
		_tell(path, bytes)
		return false
	var was_there := FileAccess.file_exists(path)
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
	good = good and FileAccess.get_size(part) == bytes.size()
	if good and move(part, path):
		return true
	# The old one can be gone by now. Then this is the only one.
	if f and not (good and was_there and in_two_steps and is_lost(FileAccess.file_exists(path), FileAccess.file_exists(part))):
		DirAccess.remove_absolute(part)
	_tell(path, bytes)
	return false


static func write_text(path: String, text: String, private := false) -> bool:
	return write(path, text.to_utf8_buffer(), private)


## After a `write` that did not work: on Windows the new file can be all there is
## then, and the next start would take it for what the player has. So `text`, what
## was there before, gets a file again. Only for who told the player that
## everything is as it was.
static func put_back(path: String, text: String) -> void:
	if not in_two_steps or _is_in(_unread, path) or not is_lost(FileAccess.file_exists(path), FileAccess.file_exists(path + PART)):
		return
	var bytes := text.to_utf8_buffer()
	var f := FileAccess.open(path, FileAccess.WRITE)
	var good := f != null and f.store_buffer(bytes)
	if f:
		f.close()
	if good and FileAccess.get_size(path) == bytes.size():
		DirAccess.remove_absolute(path + PART)
	elif f:
		DirAccess.remove_absolute(path)


## Tells the player that something is not kept, for who did not even try.
static func could_not(path: String) -> void:
	_tell(path, PackedByteArray())


static func _tell(path: String, bytes: PackedByteArray) -> void:
	if failed.is_valid():
		failed.call_deferred(is_full(path.get_base_dir(), bytes.size()))


## Puts a whole new file in its place: gives `from` the name `to`, also when
## there is such a file. Both are on one drive. True when it is in place. If not,
## `from` is still there, and on Windows `to` can be gone: then `from` is the only
## one, and the caller has to keep it and try again later. Works on a worker; on
## Windows it can take half a second.
static func move(from: String, to: String) -> bool:
	var lock := _lock_of(to)
	lock.lock()
	var good := false
	for i in TRIES + 1 if in_two_steps else 1:
		if i > 0:
			OS.delay_msec(PAUSE)
		# Something that reads it may have mended it meanwhile. Then `to` is the
		# new one, and trying again would take it away.
		good = _rename(from, to) if not in_two_steps or FileAccess.file_exists(from) else FileAccess.file_exists(to)
		if good:
			break
	lock.unlock()
	return good


static func _rename(from: String, to: String) -> bool:
	return (stand_in.call(from, to) if stand_in.is_valid() else DirAccess.rename_absolute(from, to)) == OK


# ---- what Windows can leave behind


## Whether the new file is all that is left. Beside the real one it can be half
## written, or older, and never counts.
static func is_lost(has_it: bool, has_new: bool) -> bool:
	return has_new and not has_it


## Before a file is read that must not get lost. True unless it is still only
## there under its other name. Then `write` leaves it alone until it was read
## after all. Whoever takes such a file away on purpose has to take the other one
## away first.
static func mend(path: String) -> bool:
	var good := _bring_back(path)
	_note(_unread, path, not good)
	return good


## The text of a file that must not get lost. "" when there is none, and null when
## it is there but nobody can read it, also not in a moment. Then `write` leaves
## it alone until it was read after all. It is opened only once: whoever first
## looks whether it is free and then reads it can find it held in between, take
## it for empty and write that down.
static func read(path: String) -> Variant:
	var lock := _lock_of(path)
	lock.lock()
	# What holds the new file mostly lets others read it.
	var at := path if mend(path) else path + PART
	# A new file that is gone by now got its name from somebody else.
	var all: Variant = whole(at) if FileAccess.file_exists(at) else PackedByteArray() if at == path else null
	_note(_unread, path, all == null)
	lock.unlock()
	return null if all == null else (all as PackedByteArray).get_string_from_utf8().trim_prefix("\uFEFF")


## The same for one with JSON in it. Empty when it cannot be read, or is broken.
static func json(path: String) -> Dictionary:
	var d: Variant = json_or_null(path)
	return d if d != null else {}


## Null only when it cannot be read. Who changes something in it and writes it
## back goes by this: what `write` knows can be from another thread that read it
## since.
static func json_or_null(path: String) -> Variant:
	var all: Variant = read(path)
	if all == null:
		return null
	var d: Variant = StoreFiles.parse(all)
	return d if d is Dictionary else {}


static func _bring_back(path: String) -> bool:
	if not in_two_steps or FileAccess.file_exists(path):
		return true
	# While another thread writes it, this waits until that is done.
	var lock := _lock_of(path)
	lock.lock()
	var good := not is_lost(FileAccess.file_exists(path), is_there(path + PART))
	if not good:
		good = move(path + PART, path)
		print("%s was only there under its other name%s" % [path.get_file(), "" if good else ", and still is"])
	lock.unlock()
	return good


static func _lock_of(path: String) -> Mutex:
	_lock.lock()
	var out: Mutex = _locks.get_or_add(ProjectSettings.globalize_path(path), Mutex.new())
	_lock.unlock()
	return out


static func _is_in(which: Dictionary, path: String) -> bool:
	_lock.lock()
	var out := which.has(path)
	_lock.unlock()
	return out


static func _note(which: Dictionary, path: String, on: bool) -> void:
	_lock.lock()
	if on:
		which[path] = true
	else:
		which.erase(path)
	_lock.unlock()


## Versions before this left empty files when the drive was full. Those count
## as missing, so that they are fetched again.
static func is_there(path: String) -> bool:
	return FileAccess.file_exists(path) and FileAccess.get_size(path) > 0


# ---- what somebody else holds


## What is in a file, or null when it is there but cannot be read now: a virus
## scanner can hold it, or the drive has a fault. That must never look like an
## empty file. On Windows it waits a moment first. For a worker.
static func whole(path: String) -> Variant:
	return patiently(func() -> Variant:
		var f := FileAccess.open(path, FileAccess.READ)
		var size := f.get_length() if f else 0
		var out := f.get_buffer(size) if f else PackedByteArray()
		return out if f and out.size() == size else null)


## Opened for reading, with the same patience, or null.
static func opened(path: String) -> FileAccess:
	return patiently(func() -> Variant: return FileAccess.open(path, FileAccess.READ)) if FileAccess.file_exists(path) else null


## Its MD5, with the same patience. "" when it cannot be read.
static func sum(path: String) -> String:
	var out: Variant = patiently(func() -> Variant:
		var md5 := FileAccess.get_md5(path)
		return md5 if md5 != "" else null)
	return out if out != null else ""


## What `ask` gives. While that is null it is asked again for a moment, where
## somebody else can hold a file.
static func patiently(ask: Callable) -> Variant:
	for i in TRIES if in_two_steps else 1:
		if i > 0:
			OS.delay_msec(PAUSE)
		var out: Variant = ask.call()
		if out != null:
			return out
	return null


## Less than `needs` is free there.
static func is_full(dir: String, needs: int) -> bool:
	var d := DirAccess.open(dir)
	return d != null and d.get_space_left() < needs + LITTLE
