class_name DayPlan
extends RefCounted
## Where each square and each word of the widget Play calendar goes on a card of
## some size. It tries a few arrangements and takes the one with the largest
## squares. Everything is in pixels of the screen, and squares in whole ones, so
## that all are alike, sharp and equally far apart.

## A square smaller than this, in points of the design, needs another
## arrangement. Nine, less what is lost to whole pixels.
const LEAST := 8.6
## Tried in this order until the squares are large enough. `edge`: what stays
## free at the sides, and above and below. `head`: the height of the title.
## `key`: with "Less" and "More".
const STAGES: Array[Dictionary] = [
	{"edge": Vector2(18, 18), "head": 25, "key": true},
	{"edge": Vector2(12, 11), "head": 22, "key": true},
	{"edge": Vector2(12, 11), "head": 22, "key": false},
	{"edge": Vector2(10, 11), "head": 22, "key": true},
]
const TITLE := "Play calendar"
const SMALL := 12.0


class Word:
	var text := ""
	## Its middle is in the middle of this height.
	var rect := Rect2()
	## In points of Uchii.
	var size := 12
	var weight := 800
	var soft := true


var days: PlayDays
var square := 0
var pitch := 0
## The weeks in each part. Parts lie below each other, the last one ends now.
var cols := 0
var parts := 0
var words: Array[Word] = []
## The top left corners of the five squares between "Less" and "More".
var key: Array[Vector2i] = []
var key_square := 0
var _key_pitch := 0
var _corners: Array[Vector2i] = []
var _widths := {}
var _hours := ""
var _about := ""
## How large to draw, pixels in one point of Uchii, and in one of the design.
var _u := 1.0
var _k := 1.0
var _pt := 1.0


## `form`: a size of HomeWidget. `card`: its size in pixels.
func _init(table: PlayDays, time: String, form: String, card: Vector2, u: float, k: float) -> void:
	days = table
	_u = u
	_k = k
	_pt = u * k
	_key_pitch = roundi(12 * _pt)
	key_square = _without_gap(_key_pitch)
	_hours = WidgetFacts.hours(table.total())
	_about = table.words(time)
	var best := {}
	if form == "S":
		best = {"cols": days.weeks, "parts": 1, "pitch": _fit(card - Vector2.ONE * 24 * _pt, days.weeks)}
	else:
		for stage in STAGES:
			var one := _best(card, stage, form)
			if best.is_empty() or _worth(one) > _worth(best):
				best = one
			if _without_gap(best.pitch) >= LEAST * _pt:
				break
	pitch = best.pitch
	square = _without_gap(pitch)
	cols = best.cols
	parts = best.parts
	if form == "S":
		_corners = [Vector2i(((card - _part_size()) / 2).round())]
	elif best.beside:
		_place_beside(best, card)
	else:
		_place_below(best, card)


## The top left corner of a day.
func at(week: int, row: int) -> Vector2i:
	@warning_ignore("integer_division")
	return _corners[week / cols] + Vector2i(week % cols, row) * pitch


## The space between two squares grows a little slower than they do.
static func _without_gap(of_pitch: int) -> int:
	return of_pitch - maxi(1, int(of_pitch * 0.13 + 0.35))


func _part_size() -> Vector2:
	return Vector2(cols, 7) * pitch - Vector2.ONE * (pitch - square)


# ---- choosing


## The largest pitch for so many weeks in `room`. The last square needs no space
## after it.
static func _fit(room: Vector2, weeks: int) -> int:
	var p := maxi(2, int(minf(room.x / weeks, room.y / 7)))
	while true:
		var gap := p + 1 - _without_gap(p + 1)
		if weeks * (p + 1) - gap > room.x or 7 * (p + 1) - gap > room.y:
			return p
		p += 1
	return p


func _best(card: Vector2, stage: Dictionary, form: String) -> Dictionary:
	var best := {}
	for parts_: int in range(1, 4).filter(func(n: int) -> bool: return days.weeks % n == 0):
		for bits in 32:
			# `named`: the months are above the columns, else beside each part.
			var one := {"edge": stage.edge * _pt, "head": stage.head, "named": bits & 16 == 0, "parts": parts_,
				"beside": bits & 1 > 0, "titled": bits & 2 > 0, "letters": bits & 4 > 0, "key": bits & 8 > 0}
			# Above there is always room for the title. A wide card has none for
			# the key, and with the days of the week goes with the months.
			if (not one.titled and not one.beside) or (one.key and (form == "M" or not stage.key)):
				continue
			if not one.named and (one.letters or one.beside or parts_ == 1):
				continue
			_measure(one, card)
			# Letters need rows as high as they are.
			if one.letters and one.pitch < 11 * _pt:
				continue
			if best.is_empty() or _worth(one) > _worth(best):
				best = one
	return best


## Squares can be a little smaller where that fills the card, leaves room for
## the title, the days of the week or "Less" and "More", or keeps the weeks in
## one strip. A strip much shorter than the words above it looks lost. Above some
## size larger squares are no better, and below LEAST nothing else counts.
func _worth(o: Dictionary) -> float:
	var out: float = minf(o.pitch, 24 * _pt) * (1.1 - 0.1 * o.parts)
	for good: Array in [["beside", 1.2], ["titled", 1.1], ["letters", 1.15], ["key", 1.2]]:
		out *= good[1] if o[good[0]] else 1.0
	if _without_gap(o.pitch) < LEAST * _pt:
		out *= 0.5
	return out * (0.8 if not o.beside and o.left + o.cols * o.pitch < _head_width(14) * 0.9 else 1.0)


## What an arrangement leaves for the squares. `beside`: the words stand left of
## them, not above. `titled`: with its name. `letters`: with days of the week.
func _measure(o: Dictionary, card: Vector2) -> void:
	o.cols = floori(float(days.weeks) / o.parts)
	var room: Vector2 = card - o.edge * 2
	# What the words take, at each side of the squares.
	o.side = _side_width(o) if o.beside else 0.0
	o.left = 0.0
	if not o.named:
		o.left = _wide("Sept – Dec", SMALL) + 10 * _pt
	elif o.letters:
		o.left = _wide("W", SMALL) + 6 * _pt
	o.names = 15 * _pt if o.named else 0.0
	o.between = 8 * _pt
	o.head = 0.0 if o.beside else o.head * _pt
	# On a wide card there is room for it beside the title.
	o.key_above = o.key and not o.beside and _head_width(14) + _key_width() + 24 * _pt <= room.x
	o.foot = 22 * _pt if o.key and not o.beside and not o.key_above else 0.0
	o.pitch = _fit(Vector2(room.x - o.side - o.left, (room.y - o.head - o.foot - o.between * (o.parts - 1)) / o.parts - o.names), o.cols)


func _side_width(o: Dictionary) -> float:
	var wide := maxf(_wide(_hours, 32, 900), _wide(_about, 15))
	if o.titled:
		wide = maxf(wide, _wide(TITLE, 15))
	if o.key:
		wide = maxf(wide, _key_width())
	return wide + 16 * _pt


## Of the title with the total beside it, that one in letters of this size.
func _head_width(points: float) -> float:
	return _wide(TITLE, 17, 900) + 8 * _pt + _wide(_hours + " " + _about, points)


func _key_width() -> float:
	return _wide("Less", SMALL) + _wide("More", SMALL) + 5 * _key_pitch + 12 * _pt


# ---- placing


func _place_below(o: Dictionary, card: Vector2) -> void:
	var grid := _part_size()
	if not o.named:
		# From one side to the other, as the words above.
		o.left = card.x - o.edge.x * 2 - grid.x
	var tall: float = parts * (o.names + grid.y) + (parts - 1) * o.between
	var spare: float = card.y - o.edge.y * 2 - o.head - tall - o.foot
	# Room that is left goes to a large total first.
	var big := spare > 56 * _pt
	if big:
		spare -= 42 * _pt
	var x: float = (card.x - o.left - grid.x) / 2
	# The rest between the parts, and if nothing is below them there too.
	var top: float = o.edge.y + (0.0 if o.foot > 0 else spare / 3)
	var y: float = top + o.head + (42 * _pt if big else 0.0) + (spare / 2 if o.foot > 0 else spare / 3)
	_put_parts(o, x + o.left, y)
	# The words end where the squares do, unless they need more room.
	var from := x
	var to: float = x + o.left + grid.x
	if to - from < _head_width(14):
		from = o.edge.x
		to = card.x - from
	y = top
	var line := 22 * _pt
	var end := _say(TITLE, 17, from, y, line, 900, false)
	if big:
		end = _say(_hours, 32, from, y + line, 42 * _pt, 900, false)
		_say(_about, 15, end + 7 * _pt, y + line + 5 * _pt, 42 * _pt)
	else:
		var says := _hours + " " + _about
		var points := 14 if _head_width(14) <= to - from else 13
		if _head_width(points) > to - from:
			says = _hours
		_say(says, points, end + 12 * _pt if o.key_above else to - _wide(says, points), y, line)
	if o.key_above:
		_put_key(to - _key_width(), y + line / 2)
	elif o.key:
		_put_key(to - _key_width(), card.y - o.edge.y - 7 * _pt)


func _place_beside(o: Dictionary, card: Vector2) -> void:
	var grid := _part_size()
	var tall: float = parts * (o.names + grid.y) + (parts - 1) * o.between
	# What is left is shared by both sides and the middle.
	var spare: float = (card.x - o.edge.x * 2 - o.side - o.left - grid.x) / 3
	var top := (card.y - tall) / 2
	_put_parts(o, card.x - o.edge.x - spare - grid.x, top)
	var x: float = o.edge.x + spare
	var high := (20 if o.titled else 0) + 38 + 20 + (24 if o.key else 0)
	var y := (card.y - high * _pt) / 2
	if o.titled:
		_say(TITLE, 15, x, y, 20 * _pt)
		y += 20 * _pt
	_say(_hours, 32, x, y, 38 * _pt, 900, false)
	_say(_about, 15, x, y + 38 * _pt, 20 * _pt)
	if o.key:
		_put_key(x, y + 75 * _pt)


func _put_parts(o: Dictionary, x: float, y: float) -> void:
	for n in parts:
		y += o.names
		_corners.append(Vector2i(roundi(x), roundi(y)))
		var corner := Vector2(_corners[-1])
		var from := n * cols
		var to := from + cols
		if o.named:
			_name_months(from, to)
		else:
			var names: Array = days.months(from, to).values()
			_say("%s – %s" % [names[0], names[-1]], SMALL, corner.x - o.left, corner.y, _part_size().y)
		if o.letters:
			for letter: Array in [["M", 1], ["W", 3], ["F", 5]]:
				_say(letter[0], SMALL, corner.x - o.left, corner.y + days.row_of(letter[1]) * pitch, square)
		y = corner.y + _part_size().y + o.between


## Each name stands where its month begins. The month a part begins in gets its
## name only if the next one leaves room for it.
func _name_months(from: int, to: int) -> void:
	var names := {from: PlayDays.month(days.first + from * 7)}
	names.merge(days.months(from, to), true)
	var end := at(to - 1, 0).x + square
	var last: Word = null
	for week: int in names:
		var corner := Vector2(at(week, 0))
		var wide := _wide(names[week], SMALL)
		var x := minf(corner.x, end - wide)
		if last and last.rect.end.x + 4 * _pt > x:
			words.erase(last)
		_say(names[week], SMALL, x, corner.y - 16 * _pt, 15 * _pt)
		last = words[-1]


func _put_key(x: float, middle: float) -> void:
	var y := middle - 8 * _pt
	x = _say("Less", SMALL, x, y, 16 * _pt) + 6 * _pt
	for i in 5:
		key.append(Vector2i(roundi(x) + i * _key_pitch, roundi(middle - key_square / 2.0)))
	_say("More", SMALL, key[-1].x + key_square + 6 * _pt, y, 16 * _pt)


## Returns where the word ends.
func _say(text: String, points: float, x: float, y: float, high: float, weight := 800, soft := true) -> float:
	var w := Word.new()
	w.text = text
	w.size = _size(points)
	w.weight = weight
	w.soft = soft
	w.rect = Rect2(x, y, _wide(text, points, weight), high)
	words.append(w)
	return w.rect.end.x


func _size(points: float) -> int:
	return maxi(1, roundi(points * _u))


## Asked for the same few words with every arrangement.
func _wide(text: String, points: float, weight := 800) -> float:
	var asked := [text, points, weight]
	if not _widths.has(asked):
		_widths[asked] = Look.font(weight).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _size(points)).x * _k
	return _widths[asked]
