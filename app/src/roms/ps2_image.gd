class_name Ps2Image
## One memory card of a PlayStation 2 in memory, to take folders off it and put
## others on. Nothing here touches a file: `bytes` gives a new card, and Ps2Saves
## decides what becomes of it.
##
## It is strict on purpose. Whatever it does not know, or what does not add up
## anywhere on the card, makes `read` say no, and then the card stays as it is.
## Pages that are not written keep every byte they had, so the saves of other
## games cannot change.
##
## The layout follows Ross Ridge's "PlayStation 2 Memory Card File System", and
## cards that PCSX2 wrote.

const PAGE := 512
## How far apart pages are in the file: each has 16 bytes for finding errors.
const APART := 528
const CLUSTER := 1024
## An entry of a folder has one page, so two fit in a cluster.
const ENTRY := 512
const PER_TABLE := 256
## What the table says about a cluster: free, or in use and the last of a chain.
const FREE := 0x7FFFFFFF
const LAST := 0xFFFFFFFF
const IN_USE := 0x80000000
const IS_FILE := 0x10
## Consoles give out whole thousands only.
const WHOLE := 1000
## PCSX2 keeps a sum of all it ever wrote here, at the start of the second page.
## It sees by that whether a card is still the one a state was made with.
const SUM_PAGE := 1
## A new card, as consoles prepare one of 8 MB.
const NEW_ALL := 8192
const NEW_FIRST := 41
const NEW_END := 8135
const NEW_SIZE := NEW_ALL * 2 * APART

## The parity of every byte, by column, and of the whole byte in the top bit.
static var _parity := PackedByteArray()
static var _check_of := {}


## A folder on the card. `files` is `[entry, chain]` each, `inner` whether it has
## folders of its own, which a game never makes.
class Folder:
	var name := ""
	var slot := 0
	var entry: PackedByteArray
	var chain: PackedInt64Array
	var files := []
	var inner := []


## All folders, as they stand on the card.
var folders: Array[Folder] = []

var _raw: PackedByteArray
## Changed pages, by number.
var _new := {}
var _first := 0
var _end := 0
var _root := 0
var _top := PackedInt64Array()
var _count := 0
## The table of clusters, and the clusters it lies in.
var _fat := PackedInt64Array()
var _tables := PackedInt64Array()
var _seen := PackedByteArray()


## Null when this is no card we know in every detail.
static func read(raw: PackedByteArray) -> Ps2Image:
	var i := Ps2Image.new()
	return i if i._load(raw) else null


## Nothing has ever been on it: PCSX2 makes such a file, and the first game
## prepares it.
static func is_unused(raw: PackedByteArray) -> bool:
	return raw.size() >= PAGE and raw.count(0xFF) == raw.size()


func _load(raw: PackedByteArray) -> bool:
	_raw = raw
	if raw.size() < APART * 16 or raw.size() % APART != 0:
		return false
	var head := _page(0)
	@warning_ignore("integer_division")
	var all := raw.size() / APART / 2
	_first = head.decode_u32(0x34)
	_end = head.decode_u32(0x38)
	_root = head.decode_u32(0x3C)
	if head.slice(0, Ps2Card.MAGIC.length()) != Ps2Card.MAGIC.to_ascii_buffer() or head.decode_u16(0x28) != PAGE or head.decode_u16(0x2A) != 2 or head.decode_u16(0x2C) != 16 \
		or head.decode_u32(0x30) != all or _first == 0 or _end == 0 or _end > all or _root != 0 or not is_checked(head, _raw.slice(PAGE, APART)):
		return false
	# Places the console found to be worn out. None in a file, and nobody has
	# seen how they look.
	if head.slice(0xD0, 0x150).count(0xFF) != 128:
		return false
	# Something a console was in the middle of writing, and would put back.
	var spare := head.decode_u32(0x44) * 16
	if spare == 0 or (spare + 1) * APART > raw.size() or _page(spare).count(0xFF) != PAGE:
		return false
	# Older consoles write a number here that counts from the start of the card,
	# and would lead into the blocks at its end.
	@warning_ignore("integer_division")
	_end = mini(_end, mini(all, spare / 2) - _first)
	if _end <= 0:
		return false
	return _load_table(head, all) and _look()


func _load_table(head: PackedByteArray, all: int) -> bool:
	for t in ceili(float(_end) / PER_TABLE):
		@warning_ignore("integer_division")
		var middle := head.decode_u32(0x50 + t / PER_TABLE * 4) if t < PER_TABLE * 32 else 0
		var at := _cluster(middle).decode_u32(t % PER_TABLE * 4) if middle > 0 and middle < _first else 0
		if at == 0 or at >= _first or at >= all or _tables.has(at):
			return false
		_tables.append(at)
		for n: int in _cluster(at).to_int32_array():
			_fat.append(n & 0xFFFFFFFF)
	_seen.resize(_end)
	return true


func _page(n: int) -> PackedByteArray:
	return _new[n] if _new.has(n) else _raw.slice(n * APART, n * APART + PAGE)


func _cluster(n: int) -> PackedByteArray:
	return _page(n * 2) + _page(n * 2 + 1)


func _put(n: int, data: PackedByteArray) -> void:
	_new[n * 2] = data.slice(0, PAGE)
	_new[n * 2 + 1] = data.slice(PAGE, CLUSTER)


# ---- reading


## Every folder and file, each cluster in one chain only.
func _look() -> bool:
	_top = _chain(0)
	_count = _cluster(_first).decode_u32(4) if not _top.is_empty() else 0
	if _count < 2 or _count > _top.size() * 2:
		return false
	var names := {}
	for slot in range(2, _count):
		var e := _entry(_top, slot)
		if not e.decode_u16(0) & Ps2Card.IS_THERE:
			continue
		var f := _folder(e, 0)
		if f == null or names.has(f.name):
			return false
		names[f.name] = true
		f.slot = slot
		folders.append(f)
	return true


## A file that lies beside the folders counts as one without files.
func _folder(e: PackedByteArray, deep: int) -> Folder:
	var f := Folder.new()
	f.name = Ps2Card._name(e)
	f.entry = e
	if f.name in ["", ".", ".."] or deep > Ps2Card.DEEPEST:
		return null
	if not e.decode_u16(0) & Ps2Card.IS_FOLDER:
		var own: Variant = _file(e)
		f.files = [own]
		f.inner = [null]
		return f if own != null else null
	f.chain = _chain(e.decode_u32(0x10))
	var count := e.decode_u32(4)
	if count < 2 or count > f.chain.size() * 2:
		return null
	for i in range(2, count):
		var one := _entry(f.chain, i)
		var mode := one.decode_u16(0)
		if not mode & Ps2Card.IS_THERE:
			continue
		if mode & Ps2Card.IS_FOLDER:
			var sub := _folder(one, deep + 1)
			if sub == null:
				return null
			f.inner.append(sub)
			continue
		var file: Variant = _file(one)
		if file == null:
			return null
		f.files.append(file)
	return f


## `[entry, chain]`, or null.
func _file(e: PackedByteArray) -> Variant:
	var long := e.decode_u32(4)
	if not e.decode_u16(0) & IS_FILE:
		return null
	if long == 0:
		# What it says about a place means nothing then.
		return [e, PackedInt64Array()]
	var chain := _chain(e.decode_u32(0x10))
	return [e, chain] if chain.size() * CLUSTER >= long else null


func _entry(chain: PackedInt64Array, i: int) -> PackedByteArray:
	@warning_ignore("integer_division")
	return _page((_first + chain[i / 2]) * 2 + i % 2)


## To its end. Empty when it leads out of the card, to a free cluster, or to one
## that belongs to something else as well.
func _chain(at: int) -> PackedInt64Array:
	var out := PackedInt64Array()
	while at < _end and not _seen[at]:
		_seen[at] = 1
		out.append(at)
		if _fat[at] == LAST:
			return out
		if not _fat[at] & IN_USE:
			break
		at = _fat[at] & FREE
	return PackedInt64Array()


func content(file: Array) -> PackedByteArray:
	var out := PackedByteArray()
	for c: int in file[1]:
		out.append_array(_cluster(_first + c))
	return out.slice(0, file[0].decode_u32(4))


## One word for all that is in a folder, also its times, but not where on the
## card it lies.
func word_for(f: Folder) -> String:
	var h := Ps2Card._hash()
	_tell(h, f)
	return h.finish().hex_encode()


func _tell(h: HashingContext, f: Folder) -> void:
	h.update(Ps2Card._said(f.entry))
	for file: Array in f.files:
		h.update(Ps2Card._said(file[0]))
		var data := content(file)
		if not data.is_empty():
			h.update(data)
	for sub: Variant in f.inner:
		if sub != null:
			_tell(h, sub)


## The folders of a game, as Ps2Pack has them. Null when one has something in
## it that no game makes.
func take(serial: String) -> Variant:
	var out := []
	for f in folders:
		if Ps2Card.is_of(f.name, serial):
			if not f.inner.is_empty():
				return null
			out.append({"entry": f.entry, "self": _entry(f.chain, 0), "parent": _entry(f.chain, 1), "files": f.files.map(func(file: Array) -> Array: return [file[0], content(file)])})
	return Ps2Pack.write(out)


func has(serial: String) -> bool:
	return folders.any(func(f: Folder) -> bool: return Ps2Card.is_of(f.name, serial))


## Whether the bytes for finding errors fit what the folders of a game hold.
func is_sound(serial: String) -> bool:
	for f in folders:
		if Ps2Card.is_of(f.name, serial):
			for chain: PackedInt64Array in [f.chain] + f.files.map(func(file: Array) -> PackedInt64Array: return file[1]):
				for c in chain:
					for p: int in [(_first + c) * 2, (_first + c) * 2 + 1]:
						if not is_checked(_page(p), _raw.slice(p * APART + PAGE, (p + 1) * APART)):
							return false
	return true


## The same for all pages outside of folders and files that are in use: the
## head, the tables and the top folder.
func is_sound_around() -> bool:
	var clusters := [0] + Array(_tables) + Array(_top).map(func(c: int) -> int: return _first + c)
	return clusters.all(func(c: int) -> bool: return [c * 2, c * 2 + 1].all(func(p: int) -> bool: return p == SUM_PAGE or is_checked(_page(p), _raw.slice(p * APART + PAGE, (p + 1) * APART))))


## Everything about a folder in one word, also where it lies and the bytes for
## finding errors.
func place_of(f: Folder) -> String:
	var h := Ps2Card._hash()
	_tell_place(h, f)
	return h.finish().hex_encode()


func _tell_place(h: HashingContext, f: Folder) -> void:
	h.update(f.entry)
	for chain: PackedInt64Array in [f.chain] + f.files.map(func(file: Array) -> PackedInt64Array: return file[1]):
		if not chain.is_empty():
			h.update(chain.to_byte_array())
		for c in chain:
			h.update(_raw.slice((_first + c) * 2 * APART, (_first + c + 1) * 2 * APART))
	for sub: Variant in f.inner:
		if sub != null:
			_tell_place(h, sub)


## Clusters that are in use and belong to nothing, as a game cut short leaves
## them.
func lost() -> int:
	var out := 0
	for c in _end:
		if _fat[c] & IN_USE and not _seen[c]:
			out += 1
	return out


# ---- changing


## Puts the folders of `pack` in the place of those the game has now. False when
## they do not fit, and then this image is of no use any more.
func replace(serial: String, pack: PackedByteArray) -> bool:
	var news: Variant = Ps2Pack.read(pack)
	if news == null:
		return false
	var free_slots := {}
	for f in folders:
		if Ps2Card.is_of(f.name, serial):
			if not f.inner.is_empty():
				return false
			for chain: PackedInt64Array in [f.chain] + f.files.map(func(file: Array) -> PackedInt64Array: return file[1]):
				for c in chain:
					_fat[c] = FREE
			var e := f.entry.duplicate()
			# As the console does: it only says that it is not there any more.
			e.encode_u16(0, e.decode_u16(0) & ~Ps2Card.IS_THERE)
			_put_entry(_top, f.slot, e)
			free_slots[f.name] = f.slot
	# First those that go back to where one of that name was. Otherwise a new one
	# could take such a place, and the other would go on top of it.
	for has_place: bool in [true, false]:
		for one: Dictionary in news:
			var name_ := Ps2Card._name(one.entry)
			if free_slots.has(name_) == has_place and not _add(one, free_slots.get(name_, -1)):
				return false
	_put_table()
	# PCSX2 must not take this for the card that a state was made with. Or a game
	# that goes on there believes what it knew of the card, and writes over it.
	var sum := _page(SUM_PAGE)
	var other := Crypto.new().generate_random_bytes(8)
	other[0] |= 1
	for i in 8:
		sum[i] = sum[i] ^ other[i]
	_new[SUM_PAGE] = sum
	return true


## Lowest first, and so many. Empty when there are not enough.
func _claim(many: int) -> PackedInt64Array:
	var out := PackedInt64Array()
	@warning_ignore("integer_division")
	var most := _end / WHOLE * WHOLE if _end >= WHOLE else _end
	for c in most:
		if out.size() == many:
			break
		if not _fat[c] & IN_USE:
			out.append(c)
	if out.size() < many:
		return PackedInt64Array()
	for i in many:
		_fat[out[i]] = LAST if i == many - 1 else IN_USE | out[i + 1]
	return out


func _add(one: Dictionary, slot: int) -> bool:
	if slot < 0:
		for i in range(2, _count):
			if not _entry(_top, i).decode_u16(0) & Ps2Card.IS_THERE:
				slot = i
				break
	if slot < 0:
		slot = _count
		if _count == _top.size() * 2:
			var more := _claim(1)
			if more.is_empty():
				return false
			_fat[_top[-1]] = IN_USE | more[0]
			_top.append(more[0])
			_put(_first + more[0], _blank(CLUSTER))
		_count += 1
		var top := _entry(_top, 0)
		top.encode_u32(4, _count)
		_put_entry(_top, 0, top)
	var files: Array = one.files
	var list := _claim(ceili((files.size() + 2) / 2.0))
	if list.is_empty():
		return false
	for c in list:
		_put(_first + c, _blank(CLUSTER))
	_put_entry(_top, slot, _placed(one.entry, list[0], files.size() + 2))
	var self_: PackedByteArray = _placed(one.self, 0)
	# It says which one of its parent's entries this folder is.
	self_.encode_u32(0x14, slot)
	_put_entry(list, 0, self_)
	_put_entry(list, 1, _placed(one.parent, 0))
	for i in files.size():
		var data: PackedByteArray = files[i][1]
		var chain := PackedInt64Array()
		if not data.is_empty():
			chain = _claim(ceili(float(data.size()) / CLUSTER))
			if chain.is_empty():
				return false
		for k in chain.size():
			var part := data.slice(k * CLUSTER, (k + 1) * CLUSTER)
			if part.size() < CLUSTER:
				part.append_array(_blank(CLUSTER - part.size()))
			_put(_first + chain[k], part)
		_put_entry(list, i + 2, _placed(files[i][0], chain[0] if not chain.is_empty() else LAST))
	return true


static func _blank(size: int) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(size)
	return out


static func _placed(e: PackedByteArray, at: int, long := -1) -> PackedByteArray:
	var out := e.duplicate()
	out.encode_u32(0x10, at)
	out.encode_u32(0x14, 0)
	if long >= 0:
		out.encode_u32(4, long)
	return out


func _put_entry(chain: PackedInt64Array, i: int, e: PackedByteArray) -> void:
	@warning_ignore("integer_division")
	_new[(_first + chain[i / 2]) * 2 + i % 2] = e


## Only those parts of the table that are another now.
func _put_table() -> void:
	for t in _tables.size():
		var now := PackedByteArray()
		now.resize(CLUSTER)
		for i in PER_TABLE:
			now.encode_u32(i * 4, _fat[t * PER_TABLE + i])
		if now != _cluster(_tables[t]):
			_put(_tables[t], now)


## The card with all that was changed.
func bytes() -> PackedByteArray:
	var pages := _new.keys()
	pages.sort()
	var out := PackedByteArray()
	var at := 0
	for p: int in pages:
		out.append_array(_raw.slice(at, p * APART))
		out.append_array(_new[p])
		out.append_array(check(_new[p]))
		at = (p + 1) * APART
	out.append_array(_raw.slice(at))
	return out


# ---- a new card


## An empty one of 8 MB, always the same to the last byte.
static func fresh() -> PackedByteArray:
	var head := _blank(PAGE)
	var magic := (Ps2Card.MAGIC + "1.2.0.0").to_ascii_buffer()
	for i in magic.size():
		head[i] = magic[i]
	for pair: Array in [[0x28, PAGE], [0x2A, 2], [0x2C, 16], [0x2E, 0xFF00]]:
		head.encode_u16(pair[0], pair[1])
	@warning_ignore("integer_division")
	var blocks := NEW_ALL / 8
	for pair: Array in [[0x30, NEW_ALL], [0x34, NEW_FIRST], [0x38, NEW_END], [0x40, blocks - 1], [0x44, blocks - 2], [0x50, 8]]:
		head.encode_u32(pair[0], pair[1])
	for i in range(0xD0, 0x150):
		head[i] = 0xFF
	# The kind of card, and what it can do.
	head[0x150] = 2
	head[0x151] = 0x2B
	var clusters := {0: head + _blank(PAGE)}
	var middle := _blank(CLUSTER)
	middle.fill(0xFF)
	for t in 32:
		middle.encode_u32(t * 4, 9 + t)
		var table := _blank(CLUSTER)
		for i in PER_TABLE:
			var n := t * PER_TABLE + i
			table.encode_u32(i * 4, LAST if n == 0 or n >= NEW_END else FREE)
		clusters[9 + t] = table
	clusters[8] = middle
	var top := _blank(ENTRY)
	top.encode_u16(0, 0x8427)
	top.encode_u32(4, 2)
	top[0x40] = 0x2E
	# The first of January 2000. Any time would do, if it is the same everywhere.
	for at: int in [8, 0x18]:
		top[at + 4] = 1
		top[at + 5] = 1
		top.encode_u16(at + 6, 2000)
	var above := top.duplicate()
	above.encode_u16(0, 0xA426)
	above.encode_u32(4, 0)
	above[0x41] = 0x2E
	clusters[NEW_FIRST] = top + above
	# The rest is as a console leaves it after erasing.
	var out := PackedByteArray()
	var erased := _blank(APART * 2)
	erased.fill(0xFF)
	for c in NEW_ALL:
		if clusters.has(c):
			for data: PackedByteArray in [clusters[c].slice(0, PAGE), clusters[c].slice(PAGE)]:
				out.append_array(data)
				out.append_array(check(data))
		else:
			out.append_array(erased)
	return out


# ---- the bytes for finding errors


## The 16 bytes after a page: three for each quarter of it, and four of nothing.
static func check(page: PackedByteArray) -> PackedByteArray:
	# Most pages of a card hold nothing but one byte again and again.
	var is_even := page.count(page[0]) == PAGE
	if is_even and _check_of.has(page[0]):
		return _check_of[page[0]]
	if _parity.is_empty():
		_parity = _make_parity()
	var table := _parity
	var out := PackedByteArray()
	for quarter in range(0, PAGE, 128):
		var column := 0
		var lines := 0
		var odd := 0
		for i in 128:
			var p := table[page[quarter + i]]
			if p:
				column ^= p
				if p & 0x80:
					lines ^= i
					odd += 1
		out.append(~column & 0x77)
		# The one is made of the numbers of the lines turned round.
		out.append(~(lines ^ (0x7F if odd & 1 else 0)) & 0x7F)
		out.append(~lines & 0x7F)
	out.resize(APART - PAGE)
	if is_even:
		_check_of = _check_of.merged({page[0]: out})
	return out


static func _make_parity() -> PackedByteArray:
	var out := PackedByteArray()
	for b in 256:
		var p := 0
		for pair: Array in [[0x55, 0x01], [0x33, 0x02], [0x0F, 0x04], [0xAA, 0x10], [0xCC, 0x20], [0xF0, 0x40], [0xFF, 0x80]]:
			var v: int = b & pair[0]
			v ^= v >> 4
			v ^= v >> 2
			v ^= v >> 1
			if v & 1:
				p |= pair[1]
		out.append(p)
	return out


## A page that was only erased has nothing there.
static func is_checked(page: PackedByteArray, tail: PackedByteArray) -> bool:
	return tail.slice(0, 12) == check(page).slice(0, 12) or (page.count(0xFF) == PAGE and tail.count(0xFF) == tail.size())
