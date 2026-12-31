class_name StoreShelf
extends GameShelf
## The installed games of Steam, Epic, Heroic and Xbox, by the program that
## starts them.

const NO_ART := "art"
const NEVER := "never"

## The games of the stores the player does not hide.
var _find: Callable
var _all: Array[Game] = []
var _by := {}


func _init(find: Callable) -> void:
	id = "stores"
	title = "Your store games"
	_find = find


func reload() -> void:
	_all = _find.call().duplicate()
	RomLibrary.sort(_all)
	_by = {}
	for g in _all:
		var source := source_of(g)
		if not _by.has(source):
			_by[source] = [] as Array[Game]
		_by[source].append(g)


## One of GameLibrary.SOURCES.
static func source_of(g: Game) -> String:
	return "heroic" if g.by_heroic() else g.store


func groups() -> Array[Group]:
	var out: Array[Group] = [Group.new(ALL, "All", "circles-four", _all.size())]
	for source: String in GameLibrary.SOURCES:
		if _by.has(source):
			out.append(Group.new(source, GameLibrary.SOURCES[source], GameSettings.ICONS[source], _by[source].size()))
	return out


func games(group: String) -> Array[Game]:
	return _all if group == ALL else _by.get(group, [] as Array[Game])


func kinds() -> Array:
	return [[NO_ART, "Missing artwork"], [NEVER, "Never played"]]


func passes(g: Game, filter: String) -> bool:
	match filter:
		NO_ART: return not GameFacts.missing_art(g).is_empty()
		NEVER: return GameFacts.never_played(g)
	return true


func row(g: Game, group: String) -> ListRow:
	var r := ListRow.new()
	var missing := GameFacts.missing_art(g)
	var name_: String = GameLibrary.SOURCES[source_of(g)]
	r.title = g.plain_title()
	r.game = g
	r.icon = GameSettings.ICONS[source_of(g)]
	r.below = GameFacts.commas([name_ if group == ALL else "", GameFacts.played(g), "needs an update" if g.needs_update else ""])
	r.note = GameFacts.none_of(missing)
	if g.achievements > 0:
		r.value = "%d of %d" % [g.unlocked, g.achievements]
		r.value_icon = "medal"
	var here: Array[String] = []
	here.assign(["hero", "logo"].filter(func(part: String) -> bool: return g.get(part) != "").map(func(part: String) -> String: return "a " + GameFacts.PARTS[part]))
	r.says = GameFacts.sentences(["Installed, needs an update" if g.needs_update else "Installed", "Starts in " + g.starts_in(), GameFacts.COVERS[GameFacts.cover_from(g)],
		"It has %s" % " and ".join(here) if not here.is_empty() else "", GameFacts.none_of(missing.filter(func(m: String) -> bool: return m != "cover")),
		"%d of %d achievements" % [g.unlocked, g.achievements] if g.achievements > 0 else ""])
	return r


func about(group: String) -> String:
	if group == ALL:
		return "The installed games of your stores. A store you hide in the settings is not in here."
	return "%s keeps and updates these. Uchii only starts them." % GameLibrary.SOURCES[group]


func nothing(group: String, filter: String, text: String) -> String:
	if text == "" and _all.is_empty():
		return "No store games here yet. Install one, then look for games again."
	if text == "" and filter == NO_ART:
		return "Nothing is missing here"
	if text == "" and filter == NEVER:
		return "You have played all of these"
	return super(group, filter, text)
