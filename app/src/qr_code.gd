class_name QrCode
## Makes a QR code for a short text: bytes, error correction L, versions 1 to
## 5 (up to 106 bytes), always mask 0.

const DATA := [0, 19, 34, 55, 80, 108]
const CHECK := [0, 7, 10, 15, 20, 26]


## Rows of booleans, true is dark. Empty when the text is too long.
static func make(text: String) -> Array:
	var bytes := text.to_utf8_buffer()
	var version := 1
	while version <= 5 and bytes.size() + 2 > DATA[version]:
		version += 1
	if version > 5:
		return []
	var words := _data(bytes, DATA[version])
	words.append_array(_check(words, CHECK[version]))
	var n := 17 + 4 * version
	var dark := []
	var fixed := []
	for y in n:
		dark.append([])
		fixed.append([])
		for x in n:
			dark[y].append(false)
			fixed[y].append(false)
	var set_fixed := func(x: int, y: int, on: bool) -> void:
		if x >= 0 and y >= 0 and x < n and y < n:
			dark[y][x] = on
			fixed[y][x] = true
	for corner: Vector2i in [Vector2i(3, 3), Vector2i(n - 4, 3), Vector2i(3, n - 4)]:
		for dy in range(-4, 5):
			for dx in range(-4, 5):
				var ring := maxi(absi(dx), absi(dy))
				set_fixed.call(corner.x + dx, corner.y + dy, ring != 2 and ring != 4)
	for i in range(8, n - 8):
		set_fixed.call(i, 6, i % 2 == 0)
		set_fixed.call(6, i, i % 2 == 0)
	if version > 1:
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				set_fixed.call(n - 7 + dx, n - 7 + dy, maxi(absi(dx), absi(dy)) != 1)
	_format(set_fixed, n)
	var bit := 0
	var x := n - 1
	while x > 0:
		if x == 6:
			x -= 1
		for step in n:
			# Upwards in the first pair of columns, then down, and so on.
			var up := ((x + 1) & 2) == 0
			var y := n - 1 - step if up else step
			for cx: int in [x, x - 1]:
				if fixed[y][cx]:
					continue
				var on := false
				if bit < words.size() * 8:
					on = (words[bit >> 3] >> (7 - (bit & 7))) & 1 == 1
				bit += 1
				dark[y][cx] = on != ((cx + y) % 2 == 0)
		x -= 2
	return dark


static func _format(set_fixed: Callable, n: int) -> void:
	# Level L is 01, mask 0 is 000.
	var data := 0b01000
	var rest := data
	for i in 10:
		rest = (rest << 1) ^ ((rest >> 9) * 0x537)
	var bits := (data << 10 | rest) ^ 0x5412
	var b := func(i: int) -> bool: return (bits >> i) & 1 == 1
	for i in 6:
		set_fixed.call(8, i, b.call(i))
	set_fixed.call(8, 7, b.call(6))
	set_fixed.call(8, 8, b.call(7))
	set_fixed.call(7, 8, b.call(8))
	for i in range(9, 15):
		set_fixed.call(14 - i, 8, b.call(i))
	for i in 8:
		set_fixed.call(n - 1 - i, 8, b.call(i))
	for i in range(8, 15):
		set_fixed.call(8, n - 15 + i, b.call(i))
	set_fixed.call(8, n - 8, true)


static func _data(bytes: PackedByteArray, size: int) -> PackedByteArray:
	var bits := "0100" + _bits(bytes.size())
	for byte in bytes:
		bits += _bits(byte)
	bits += "0000".left(size * 8 - bits.length())
	while bits.length() % 8 != 0:
		bits += "0"
	var out := PackedByteArray()
	for i in range(0, bits.length(), 8):
		out.append(bits.substr(i, 8).bin_to_int())
	var pad := 0xEC
	while out.size() < size:
		out.append(pad)
		pad = 0x11 if pad == 0xEC else 0xEC
	return out


static func _bits(byte: int) -> String:
	return String.num_int64(byte, 2).lpad(8, "0")


## Reed-Solomon over GF(256).
static func _check(data: PackedByteArray, size: int) -> PackedByteArray:
	var divisor := PackedByteArray()
	divisor.resize(size)
	divisor[size - 1] = 1
	var root := 1
	for i in size:
		for j in size:
			divisor[j] = _times(divisor[j], root)
			if j + 1 < size:
				divisor[j] ^= divisor[j + 1]
		root = _times(root, 2)
	var rest := PackedByteArray()
	rest.resize(size)
	for byte in data:
		var factor := byte ^ rest[0]
		rest.remove_at(0)
		rest.append(0)
		for i in size:
			rest[i] ^= _times(divisor[i], factor)
	return rest


static func _times(a: int, b: int) -> int:
	var out := 0
	for i in range(7, -1, -1):
		out = (out << 1) ^ ((out >> 7) * 0x11D)
		out ^= ((b >> i) & 1) * a
	return out & 0xFF
