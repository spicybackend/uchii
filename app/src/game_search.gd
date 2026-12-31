class_name GameSearch
## Finds games by a few letters: part of a word, first letters ("bg3"), and
## numbers either way round ("ff7" finds FINAL FANTASY VII).

const ROMAN := {
	"ii": "2", "iii": "3", "iv": "4", "v": "5", "vi": "6", "vii": "7", "viii": "8", "ix": "9", "x": "10",
	"xi": "11", "xii": "12", "xiii": "13", "xiv": "14", "xv": "15", "xvi": "16",
}
const PLAIN := {
	"à": "a", "á": "a", "â": "a", "ã": "a", "ä": "a", "å": "a", "ā": "a", "æ": "ae", "ç": "c", "è": "e", "é": "e", "ê": "e", "ë": "e", "ē": "e",
	"ì": "i", "í": "i", "î": "i", "ï": "i", "ī": "i", "ñ": "n", "ò": "o", "ó": "o", "ô": "o", "õ": "o", "ö": "o", "ø": "o", "ō": "o",
	"ù": "u", "ú": "u", "û": "u", "ü": "u", "ū": "u", "ý": "y", "ß": "ss", "'": "", "’": "", "®": "", "™": "",
}


## Titles that were taken apart already, see `learn`.
static var _known := {}


## The best matches first. Without text, the games in the order they came.
static func find(games: Array[Game], text: String) -> Array[Game]:
	var wanted := "".join(words(text))
	if wanted == "":
		return games.duplicate()
	# By how well they match. Each keeps the order the games came in.
	var found := {}
	for i in games.size():
		var s := score(games[i].title, wanted)
		if games[i].is_system():
			# "snes" as well as "Super Nintendo".
			s = maxi(s, score(RomSystems.ALL[games[i].id].short, wanted))
		if s > 0:
			if not found.has(s):
				found[s] = [] as Array[Game]
			found[s].append(games[i])
	var out: Array[Game] = []
	for s: int in [4, 3, 2, 1]:
		out.append_array(found.get(s, [] as Array[Game]))
	return out


## Takes titles apart ahead of time, on a worker: with thousands of games that
## is what takes long, and it would be done again for each letter.
static func learn(games: Array[Game]) -> void:
	var titles := games.map(func(g: Game) -> String: return g.title)
	WorkerThreadPool.add_task(func() -> void:
		var out := {}
		for title: String in titles:
			if not out.has(title):
				out[title] = _apart(title)
		_have.call_deferred(out))


static func _have(known: Dictionary) -> void:
	_known = known


static func forget() -> void:
	_known = {}


## 0 is no match. `wanted` has no spaces.
static func score(title: String, wanted: String) -> int:
	var best := 0
	for one: Array in _known[title] if _known.has(title) else _apart(title):
		var from: PackedStringArray = one[0]
		if from.is_empty():
			continue
		if from[0].begins_with(wanted):
			return 4
		if best < 3 and from[0].contains(wanted):
			for i in range(1, from.size()):
				if from[i].begins_with(wanted):
					best = 3
					break
			if wanted.length() > 2:
				best = maxi(best, 1)
		if best < 2 and wanted.length() > 1 and one[1].contains(wanted):
			best = 2
	return best


## A title as it is written, and with its numbers in figures: `[what is left
## from each word on, the first letters]` each.
static func _apart(title: String) -> Array:
	var as_written := words(title)
	var in_numbers: Array[String] = []
	for w in as_written:
		in_numbers.append(ROMAN.get(w, w))
	var out := []
	for list: Array[String] in [as_written, in_numbers] if in_numbers != as_written else [as_written]:
		var from := PackedStringArray()
		var first := ""
		for i in list.size():
			from.append("".join(list.slice(i)))
			# Numbers count whole: "ff13", not "ff1".
			first += list[i] if list[i].is_valid_int() or (list == as_written and ROMAN.has(list[i])) else list[i].left(1)
		out.append([from, first])
	return out


static func words(text: String) -> Array[String]:
	var out: Array[String] = []
	var word := ""
	for c in text.to_lower():
		c = PLAIN.get(c, c)
		if c == "":
			continue
		var letter := c.unicode_at(0) > 127 or (c >= "a" and c <= "z") or c.is_valid_int()
		# "Persona5" and "5Royal" split between letters and numbers.
		if letter and word != "" and word[-1].is_valid_int() != c[0].is_valid_int():
			out.append(word)
			word = ""
		if letter:
			word += c
		elif word != "":
			out.append(word)
			word = ""
	if word != "":
		out.append(word)
	return out
