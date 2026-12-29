class_name GameSort
## The orders the home screen can keep its games in by itself.

const OWN := "own"
## The name, its icon, and what the usual direction and the other are called.
const ALL := {
	"last": ["Last played", "clock-counter-clockwise", "Newest first", "Oldest first"],
	"installed": ["Installed", "calendar-blank", "Newest first", "Oldest first"],
	"name": ["Name", "text-aa", "A to Z", "Z to A"],
	"most": ["Play time", "trophy", "Most first", "Least first"],
}


## `games` in the order of `by`, as numbers. Those it says nothing about, like
## games never played, come last either way.
static func order(games: Array[Game], by: String, flipped: bool) -> Array[int]:
	var out: Array[int] = []
	out.assign(range(games.size()))
	out.sort_custom(func(a: int, b: int) -> bool:
		var x := _value(games[a], by)
		var y := _value(games[b], by)
		if x != y:
			return x > 0 and (y == 0 or (x > y) != flipped)
		var names := games[a].title.naturalnocasecmp_to(games[b].title)
		if names == 0:
			return games[a].key() < games[b].key()
		return (names < 0) != (flipped and by == "name"))
	return out


static func _value(g: Game, by: String) -> int:
	match by:
		"last": return g.last_played
		"installed": return g.installed
		"most": return g.minutes
	return 0
