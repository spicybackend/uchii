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


## The best matches first. Without text, the games in the order they came.
static func find(games: Array[Game], text: String) -> Array[Game]:
	var wanted := "".join(words(text))
	if wanted == "":
		return games.duplicate()
	var found := []
	for i in games.size():
		var s := score(games[i].title, wanted)
		if games[i].is_system():
			# "snes" as well as "Super Nintendo".
			s = maxi(s, score(RomSystems.ALL[games[i].id].short, wanted))
		if s > 0:
			found.append([s, i])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] if a[0] != b[0] else a[1] < b[1])
	var out: Array[Game] = []
	for f: Array in found:
		out.append(games[f[1]])
	return out


## 0 is no match. `wanted` has no spaces.
static func score(title: String, wanted: String) -> int:
	var best := 0
	var as_written := words(title)
	var in_numbers: Array[String] = []
	for w in as_written:
		in_numbers.append(ROMAN.get(w, w))
	for list: Array[String] in [as_written, in_numbers]:
		if "".join(list).begins_with(wanted):
			return 4
		var first := ""
		for i in list.size():
			if "".join(list.slice(i)).begins_with(wanted):
				best = maxi(best, 3)
			# Numbers count whole: "ff13", not "ff1".
			first += list[i] if list[i].is_valid_int() or (list == as_written and ROMAN.has(list[i])) else list[i].left(1)
		if wanted.length() > 1 and first.contains(wanted):
			best = maxi(best, 2)
		if wanted.length() > 2 and "".join(list).contains(wanted):
			best = maxi(best, 1)
	return best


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
