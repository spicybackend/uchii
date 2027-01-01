class_name GameShelf
extends RefCounted
## What a page with a long list shows: groups on the left, and the games of
## each. GamesPage draws it and moves about in it, and knows nothing about
## where the games are from. Another list is one more of these.

## Other games, or something that decides which ones show.
signal changed
## Rows say something else now.
signal told

const ALL := "all"
const EVERY := "all"
const BY_NAME := "name"
const BY_SIZE := "size"


class Group:
	## There is something in it, but nobody can say how much.
	const UNKNOWN := -1

	var id := ""
	var name := ""
	## Where there is no room for the name.
	var short := ""
	var icon := ""
	## Its own shape is drawn instead of the icon.
	var system := ""
	var count := 0

	func _init(id_: String, name_: String, icon_: String, count_: int, system_ := "") -> void:
		id = id_
		name = name_
		short = RomSystems.ALL[system_].short if system_ != "" else name_
		icon = icon_
		count = count_
		system = system_


var id := ""
var title := ""


## False while the list is being put together.
func is_ready() -> bool:
	return true


## Looks again at what there is.
func reload() -> void:
	pass


func groups() -> Array[Group]:
	return []


## By name. Do not change the list.
func games(_group: String) -> Array[Game]:
	return []


## `[id, name]` each, besides everything.
func kinds() -> Array:
	return []


## Those the player can choose from, with everything first. One that nothing is
## in is left out.
func filters() -> Array:
	return [[EVERY, "All"]] + kinds().filter(func(f: Array) -> bool: return games(ALL).any(passes.bind(f[0])))


func name_of(filter: String) -> String:
	for f: Array in kinds():
		if f[0] == filter:
			return f[1]
	return "All"


func passes(_g: Game, _filter: String) -> bool:
	return true


func has_sizes() -> bool:
	return false


## In bytes, 0 when not known.
func size_of(_g: Game) -> int:
	return 0


func row(_g: Game, _group: String) -> ListRow:
	return ListRow.new()


## What the button for all games in the list is called, with so many in it, or ""
## when there is nothing to do.
func for_all(shown: int) -> String:
	return "All of these" if shown > 0 else ""


## For the bottom of the page, while the player is on a group.
func about(_group: String) -> String:
	return ""


## In place of the list, when it is empty. `text` is what was searched for.
func nothing(_group: String, filter: String, text: String) -> String:
	if text == "":
		return "No games here yet"
	return "No game matches “%s”" % text + (" under “%s”" % name_of(filter) if filter != EVERY else "")


## The player looks at this group.
func opened(_group: String) -> void:
	pass


## The page is gone.
func closed() -> void:
	pass


## The games to show. Without a search they stay in their order by name, with
## one the best matches come first.
func sift(group: String, filter: String, text: String, sort: String) -> Array[Game]:
	var out := games(group)
	if filter != EVERY:
		out = out.filter(passes.bind(filter))
	if text.strip_edges() != "":
		out = GameSearch.find(out, text)
	return by_size(out) if sort == BY_SIZE and has_sizes() else out


## The largest first. Numbers sort far faster than games do.
func by_size(all: Array[Game]) -> Array[Game]:
	var order := PackedInt64Array()
	for i in all.size():
		order.append(-(size_of(all[i]) << 20) + i)
	order.sort()
	var out: Array[Game] = []
	for n in order:
		out.append(all[n & 0xFFFFF])
	return out


## Both hold the very same objects.
static func _is_made_of(a: Array, b: Array) -> bool:
	return a.size() == b.size() and range(a.size()).all(func(i: int) -> bool: return is_same(a[i], b[i]))


static func count(n: int) -> String:
	return "No games" if n == 0 else "1 game" if n == 1 else "%d games" % n


## One group for each system in `by_system`, and all of them first.
static func by_system(all: int, sizes: Dictionary) -> Array[Group]:
	var out: Array[Group] = [Group.new(ALL, "All", "circles-four", all)]
	for system: String in RomSystems.ALL:
		if sizes.get(system, 0) > 0:
			out.append(Group.new(system, RomSystems.name_of(system), "", sizes[system], system))
	return out
