class_name Vdf
## Reads Valve's text KeyValues files (.acf, .vdf). Keys are lower-cased,
## because Steam is not consistent about their case.


static func parse(text: String) -> Dictionary:
	var root := {}
	var stack: Array[Dictionary] = [root]
	var key := ""
	var have_key := false
	var i := 0
	var n := text.length()
	while i < n:
		var c := text[i]
		if c == "\"":
			var token := ""
			var start := i + 1
			i = start
			while i < n and text[i] != "\"":
				if text[i] == "\\" and i + 1 < n:
					token += text.substr(start, i - start) + _unescape(text[i + 1])
					i += 2
					start = i
				else:
					i += 1
			token += text.substr(start, i - start)
			if have_key:
				stack[-1][key] = token
				have_key = false
			else:
				key = token.to_lower()
				have_key = true
		elif c == "{":
			var child := {}
			if have_key:
				# A repeated block adds to the first one.
				var old: Variant = stack[-1].get(key)
				if old is Dictionary:
					child = old
				stack[-1][key] = child
			stack.append(child)
			have_key = false
		elif c == "}":
			if stack.size() > 1:
				stack.pop_back()
			have_key = false
		elif c == "/" and i + 1 < n and text[i + 1] == "/":
			while i < n and text[i] != "\n":
				i += 1
		i += 1
	return root


static func read(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	return parse(f.get_as_text()) if f else {}


## The block at `keys`, or an empty one.
static func block(d: Dictionary, keys: Array) -> Dictionary:
	for k: String in keys:
		var v: Variant = d.get(k.to_lower())
		if not v is Dictionary:
			return {}
		d = v
	return d


static func _unescape(c: String) -> String:
	match c:
		"n": return "\n"
		"t": return "\t"
	return c
