class_name HomeLayout
extends RefCounted
## Which cell of the home screen holds what. Everything is where the player put
## it, and what is left is an empty slot. Where a widget lies over a game's
## place, the game waits in the nearest empty slot.

enum { GAME, WIDGET, SLOT }

## Cells a widget covers, by the number of rows. Tiles change size with the
## rows; widgets stay about as large as they were, so they stay readable.
## The widest one can be wider than a narrow screen, which then scrolls.
const CELLS := {
	1: {"S": Vector2i(1, 1), "M": Vector2i(1, 1), "L": Vector2i(1, 1), "XL": Vector2i(2, 1)},
	2: {"S": Vector2i(1, 1), "M": Vector2i(2, 1), "L": Vector2i(2, 2), "XL": Vector2i(4, 1)},
	3: {"S": Vector2i(2, 2), "M": Vector2i(3, 2), "L": Vector2i(3, 3), "XL": Vector2i(6, 2)},
}


class Spot:
	var kind := SLOT
	## Which game or widget; -1 for an empty slot.
	var n := -1
	var rect := Rect2i()


var rows := 2
var cols := 0
var spots: Array[Spot] = []
var _cover := {}


## `screen` is how many columns fit without scrolling. `places`: the cell of
## each game by its key. Games without one follow the last game, in the order
## of `flow`; without any places they flow round the widgets from the top down.
## The widget `first` goes where it is told and the others make way.
##
## A new game does not get the place of one that is not here now: it may be
## hidden, on a card that comes late, or not found yet. `taken`: those that are
## surely coming back. Of the others, one screen full is kept free at most.
static func arrange(keys: Array[String], widgets: Array[HomeWidget], in_rows: int, screen: int, places := {}, flow: Array[int] = [], first: HomeWidget = null, taken: Array = []) -> HomeLayout:
	var l := HomeLayout.new()
	l.rows = in_rows
	var order := range(widgets.size())
	if first:
		order.sort_custom(func(a: int, b: int) -> bool: return widgets[a] == first and widgets[b] != first)
	for n: int in order:
		var size: Vector2i = CELLS[in_rows][widgets[n].size]
		var at := widgets[n].wanted(in_rows)
		at = Vector2i(maxi(0, at.x), clampi(at.y, 0, in_rows - size.y))
		l._put(WIDGET, n, Rect2i(l._nearest(at, size, screen), size))
	l._put_games(keys, places, flow, taken, screen * in_rows)
	l.cols = maxi(l.cols, screen)
	for x in l.cols:
		for y in in_rows:
			if not l._cover.has(Vector2i(x, y)):
				l._put(SLOT, -1, Rect2i(x, y, 1, 1))
	return l


func _put_games(keys: Array[String], places: Dictionary, flow: Array[int], taken: Array, most: int) -> void:
	# `{ cell: whether its game is surely coming back }`
	var held := {}
	for key: String in places:
		held[places[key]] = false
	for key: String in taken:
		if places.has(key):
			held[places[key]] = true
	var last := Vector2i(-1, rows - 1)
	var placed: Array[int] = []
	placed.assign(range(keys.size()).filter(func(n: int) -> bool: return places.has(keys[n])))
	# By key when two share a place, so it never depends on who played last.
	placed.sort_custom(func(a: int, b: int) -> bool:
		var x: Vector2i = places[keys[a]]
		var y: Vector2i = places[keys[b]]
		return before(x, y) if x != y else keys[a] < keys[b])
	var waiting: Array[int] = []
	for n in placed:
		var at: Vector2i = places[keys[n]]
		if _cover.has(at):
			waiting.append(n)
		else:
			_put(GAME, n, Rect2i(at, Vector2i.ONE))
			last = at if before(last, at) else last
	for n in waiting:
		var at := _nearest_slot(places[keys[n]])
		_put(GAME, n, Rect2i(at, Vector2i.ONE))
		last = at if before(last, at) else last
	var cell := _after(last)
	for n: int in flow if not flow.is_empty() else range(keys.size()):
		if places.has(keys[n]):
			continue
		cell = _free_from(cell, held, most)
		_put(GAME, n, Rect2i(cell, Vector2i.ONE))


## The first cell from `cell` on that is nobody's. If more than `most` of those
## it passes belong to games that are gone for long, it is the first of these.
func _free_from(cell: Vector2i, held: Dictionary, most: int) -> Vector2i:
	var first := cell
	var passed := 0
	while _cover.has(cell) or held.has(cell):
		if not _cover.has(cell) and not held[cell]:
			first = cell if passed == 0 else first
			passed += 1
			if passed > most:
				return first
		cell = _after(cell)
	return cell


## Whether `a` comes before `b`: down each column, then on to the next.
static func before(a: Vector2i, b: Vector2i) -> bool:
	return a.x < b.x or (a.x == b.x and a.y < b.y)


## How many games come before game `n`.
func rank(n: int) -> int:
	var at := find(GAME, n)
	var out := 0
	for s in spots:
		if at and s.kind == GAME and before(s.rect.position, at.rect.position):
			out += 1
	return out


## The first game from the top left, or null.
func first_game() -> Spot:
	var out: Spot = null
	for s in spots:
		if s.kind == GAME and (out == null or before(s.rect.position, out.rect.position)):
			out = s
	return out


# ---- moving. Each gives the new cell of everything that moves, by its place
# in `spots`, or nothing when it can not be done.


## `s` trades places with what is next to it. With a widget beside it, the
## widget goes to one side and all that was along that side to the other.
func step_aside(s: Spot, way: Vector2i) -> Dictionary:
	var out := _trade(s, way)
	if not out.is_empty():
		return out
	for cell in _cells(_beside(s.rect, way, 1)):
		var there := at(cell)
		if there and there.kind == WIDGET:
			out = _trade(there, -way)
			if out.has(spots.find(s)):
				return out
	# Nothing fits side by side: over it, to the first place that does.
	for far in range(2, maxi(cols, rows) + 1):
		out = into(s, s.rect.position + way * far)
		if not out.is_empty():
			return out
	return {}


## `s` goes to `to` and what is there takes its place.
func into(s: Spot, to: Vector2i) -> Dictionary:
	var target := Rect2i(to, s.rect.size)
	if to == s.rect.position or not _is_inside(target):
		return {}
	var out := {spots.find(s): to}
	var left: Array[Vector2i] = _cells(s.rect).filter(func(c: Vector2i) -> bool: return not target.has_point(c))
	for cell in _cells(target):
		var there := at(cell)
		if there == s:
			continue
		var free: Vector2i = left.pop_front()
		if there and there.rect.size == s.rect.size and there.rect.position == to:
			out[spots.find(there)] = s.rect.position
		elif there and there.rect.size != Vector2i.ONE:
			return {}
		elif there and there.kind != SLOT:
			out[spots.find(there)] = free
	return out


## `s` and the least that lies along its side change sides, if no widget sticks
## out of that.
func _trade(s: Spot, way: Vector2i) -> Dictionary:
	var deep := absi(s.rect.size.x * way.x + s.rect.size.y * way.y)
	# As far as the widest widget goes.
	for k in range(1, 7):
		var block := _beside(s.rect, way, k)
		if not _is_inside(block):
			return {}
		var out := {spots.find(s): s.rect.position + way * k}
		var fits := true
		for cell in _cells(block):
			var there := at(cell)
			if there and there.kind != SLOT:
				fits = fits and block.encloses(there.rect)
				out[spots.find(there)] = there.rect.position - way * deep
		if fits:
			return out
	return {}


static func _beside(r: Rect2i, way: Vector2i, k: int) -> Rect2i:
	match way:
		Vector2i.LEFT: return Rect2i(r.position.x - k, r.position.y, k, r.size.y)
		Vector2i.RIGHT: return Rect2i(r.end.x, r.position.y, k, r.size.y)
		Vector2i.UP: return Rect2i(r.position.x, r.position.y - k, r.size.x, k)
	return Rect2i(r.position.x, r.end.y, r.size.x, k)


func _is_inside(r: Rect2i) -> bool:
	return r.position.x >= 0 and r.position.y >= 0 and r.end.y <= rows


static func _cells(r: Rect2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for x in range(r.position.x, r.end.x):
		for y in range(r.position.y, r.end.y):
			out.append(Vector2i(x, y))
	return out


## Where the widgets go so that `games` games leave no empty slot before one.
static func tightened(widgets: Array[HomeWidget], in_rows: int, games: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	out.resize(widgets.size())
	var order := range(widgets.size())
	order.sort_custom(func(a: int, b: int) -> bool: return before(widgets[a].wanted(in_rows), widgets[b].wanted(in_rows)))
	var l := HomeLayout.new()
	l.rows = in_rows
	for n: int in order:
		var size: Vector2i = CELLS[in_rows][widgets[n].size]
		var want := widgets[n].wanted(in_rows)
		want.y = clampi(want.y, 0, in_rows - size.y)
		# The first column that the games do not fill up to.
		var free := 0
		var x := 0
		while x < want.x:
			for y in in_rows:
				free += 0 if l._cover.has(Vector2i(x, y)) else 1
			if free > games:
				break
			x += 1
		while not l._is_free(Rect2i(Vector2i(x, want.y), size)):
			x += 1
		out[n] = Vector2i(x, want.y)
		l._put(WIDGET, n, Rect2i(out[n], size))
	return out


## The first column with nothing after it, not counting `but`.
func end_without(but: Spot) -> int:
	var out := 0
	for s in spots:
		if s.kind != SLOT and s != but:
			out = maxi(out, s.rect.end.x)
	return out


func index_at(cell: Vector2i) -> int:
	return _cover[cell]


func at(cell: Vector2i) -> Spot:
	return spots[_cover[cell]] if _cover.has(cell) else null


func find(kind: int, n: int) -> Spot:
	for s in spots:
		if s.kind == kind and s.n == n:
			return s
	return null


## The cell one step from `from`. It remembers the row and column, so going
## past a large widget and back ends where it began.
func step(from: Vector2i, way: Vector2i) -> Vector2i:
	var here := at(from)
	if here == null:
		return Vector2i.ZERO
	var to := from
	match way:
		Vector2i.LEFT: to.x = here.rect.position.x - 1
		Vector2i.RIGHT: to.x = here.rect.end.x
		Vector2i.UP: to.y = here.rect.position.y - 1
		Vector2i.DOWN: to.y = here.rect.end.y
	return to if _cover.has(to) else from


func _after(cell: Vector2i) -> Vector2i:
	return Vector2i(cell.x, cell.y + 1) if cell.y + 1 < rows else Vector2i(cell.x + 1, 0)


func _nearest_slot(to: Vector2i) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_away := 0
	for x in cols + 1:
		for y in rows:
			var c := Vector2i(x, y)
			var away := absi(c.x - to.x) + absi(c.y - to.y)
			if not _cover.has(c) and (best.x < 0 or away < best_away):
				best = c
				best_away = away
	return best


## The free place closest to `to`, without leaving the first screen if possible.
## Of two as close, one in the same row, then the one to the right.
func _nearest(to: Vector2i, size: Vector2i, screen: int) -> Vector2i:
	if _is_free(Rect2i(to, size)):
		return to
	var best := Vector2i(-1, 0)
	var best_away := 0
	for x in range(maxi(0, screen - size.x), -1, -1):
		for y in rows - size.y + 1:
			var away := (absi(x - to.x) + absi(y - to.y)) * 2 + (1 if y != to.y else 0)
			if (best.x < 0 or away < best_away) and _is_free(Rect2i(Vector2i(x, y), size)):
				best = Vector2i(x, y)
				best_away = away
	if best.x >= 0:
		return best
	while not _is_free(Rect2i(to, size)):
		to.x += 1
	return to


func _is_free(r: Rect2i) -> bool:
	for x in range(r.position.x, r.end.x):
		for y in range(r.position.y, r.end.y):
			if _cover.has(Vector2i(x, y)):
				return false
	return true


func _put(kind: int, n: int, r: Rect2i) -> void:
	var s := Spot.new()
	s.kind = kind
	s.n = n
	s.rect = r
	for x in range(r.position.x, r.end.x):
		for y in range(r.position.y, r.end.y):
			_cover[Vector2i(x, y)] = spots.size()
	spots.append(s)
	cols = maxi(cols, r.end.x)
