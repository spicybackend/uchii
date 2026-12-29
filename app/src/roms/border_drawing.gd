class_name BorderDrawing
## Uchii's own borders. They are drawn for the size of the screen, so nothing
## is stretched. No names or logos of the real machines.

## `[body, darker, lighter, buttons, cross]`
const SHELLS := {
	"stone": ["#C9C5BC", "#A39F97", "#DEDBD3", "#8E3A5E", "#34333A"],
	"mint": ["#A9D8C2", "#7FB39B", "#C8EBDB", "#3E5A50", "#2E3F39"],
	"berry": ["#D4537A", "#A93A5D", "#E67C9C", "#5E2A40", "#3A2230"],
	"grape": ["#7A66B8", "#5B4994", "#9886D0", "#E3DDF5", "#2F2650"],
	"butter": ["#F0CE6A", "#CBA744", "#F8E09A", "#5A4A20", "#443A1E"],
	"coal": ["#37363C", "#232227", "#4C4B53", "#8B8897", "#6A6874"],
}
const TVS := {
	"walnut": ["#7A4E33", "#59361F", "#95654A"],
	"night": ["#2C2B31", "#1B1A1F", "#403F48"],
	"cream": ["#E4D8C2", "#C2B395", "#F2EADB"],
}


## Where the game goes on a screen of this size. `lines`: how many the system
## has, for whole steps that keep its pixels even, or 0.
static func window(kind: String, size: Vector2i, aspect: float, lines: int) -> Rect2i:
	var tall := size.y * {"shell": 0.8, "tv": 0.84}.get(kind, 1.0) as float
	tall = minf(tall, size.x * {"shell": 0.66, "tv": 0.76}.get(kind, 0.9) / aspect)
	if kind == "shell" and lines > 0 and tall >= lines:
		tall = floorf(tall / lines) * lines
	var px := Vector2i(roundi(tall * aspect), roundi(tall))
	var at := (size - px) / 2
	if kind != "dots":
		# A little higher than the middle, as on the real ones.
		at.y = int(at.y * (0.8 if kind == "shell" else 0.92))
	return Rect2i(at, px)


static func svg(kind: String, colour: String, size: Vector2i, w: Rect2i) -> String:
	var inside := ""
	match kind:
		"shell": inside = _shell(SHELLS[colour], size, w)
		"tv": inside = _tv(TVS[colour], size, w)
		"dots": inside = _dots(colour, size, w)
	return "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"%d\" height=\"%d\" viewBox=\"0 0 %d %d\">%s</svg>" % [size.x, size.y, size.x, size.y, inside]


## A rounded box as a path, so that another can be cut out of it.
static func _box(r: Rect2, round_: float) -> String:
	var a := r.position
	var b := r.end
	var q := minf(round_, minf(r.size.x, r.size.y) / 2)
	return "M%.1f %.1fH%.1fQ%.1f %.1f %.1f %.1fV%.1fQ%.1f %.1f %.1f %.1fH%.1fQ%.1f %.1f %.1f %.1fV%.1fQ%.1f %.1f %.1f %.1fZ" % [
		a.x + q, a.y, b.x - q, b.x, a.y, b.x, a.y + q, b.y - q, b.x, b.y, b.x - q, b.y, a.x + q, a.x, b.y, a.x, b.y - q, a.y + q, a.x, a.y, a.x + q, a.y]


## `outer` filled, with the game's window left open.
static func _around(outer: Rect2, round_: float, w: Rect2, hole: float, fill: String) -> String:
	return "<path fill-rule=\"evenodd\" fill=\"%s\" d=\"%s%s\"/>" % [fill, _box(outer, round_), _box(w, hole)]


static func _fade(id: String, from: String, to: String) -> String:
	return "<linearGradient id=\"%s\" x1=\"0\" y1=\"0\" x2=\"0\" y2=\"1\"><stop offset=\"0\" stop-color=\"%s\"/><stop offset=\"1\" stop-color=\"%s\"/></linearGradient>" % [id, from, to]


static func _circle(at: Vector2, r: float, fill: String, more := "") -> String:
	return "<circle cx=\"%.1f\" cy=\"%.1f\" r=\"%.1f\" fill=\"%s\" %s/>" % [at.x, at.y, r, fill, more]


static func _shell(c: Array, size: Vector2i, w: Rect2) -> String:
	var u := size.y / 100.0
	var all := Rect2(Vector2.ZERO, size)
	var out := "<defs>%s%s</defs>" % [_fade("b", c[2], c[0]), _fade("l", "#3B3A42", "#2A2930")]
	out += _around(all, 0, w, 0, "url(#b)")
	# The seam near the top and the edge at the bottom.
	out += "<path d=\"M0 %.1fH%d\" stroke=\"%s\" stroke-width=\"%.1f\"/>" % [2.6 * u, size.x, c[1], 0.35 * u]
	out += "<path fill=\"%s\" opacity=\"0.35\" d=\"M0 %.1fH%dV%dH0Z\"/>" % [c[1], 97.0 * u, size.x, size.y]
	# The dark glass around the picture, with one corner rounder.
	var rim := (4.0 if w.size.x > size.x * 0.58 else 7.0) * u
	var glass := Rect2(w).grow_individual(rim, 5 * u, rim, 5.5 * u)
	out += "<path fill=\"%s\" fill-rule=\"evenodd\" d=\"%s%s\"/>" % [c[1], _box(glass.grow(0.6 * u), 4 * u), _box(w, 0)]
	out += _around(glass, 3.4 * u, w, 0, "url(#l)")
	out += "<path fill=\"none\" stroke=\"#15141A\" stroke-width=\"%.1f\" d=\"%s\"/>" % [0.5 * u, _box(Rect2(w).grow(0.25 * u), 0)]
	# A small light on the glass.
	out += _circle(Vector2(glass.position.x + rim * 0.5, w.get_center().y - 4 * u), 0.9 * u, "#E8485A") + _circle(Vector2(glass.position.x + rim * 0.5 - 0.2 * u, w.get_center().y - 4.2 * u), 0.3 * u, "#FFC2C8")
	var side := glass.position.x
	if side < 14 * u:
		return out
	# Controls beside the picture, as big as there is room for.
	var r := minf(side * 0.35, 12.5 * u)
	var left := Vector2(side / 2, size.y * 0.47)
	var right := Vector2(size.x - side / 2, size.y * 0.47)
	var arm := r * 0.34
	out += _circle(left, r * 1.18, c[1], "opacity=\"0.35\"")
	for lift: float in [0.05, 0.0]:
		var fill: String = "#" + Color(c[4]).darkened(0.5).to_html(false) if lift > 0 else c[4]
		var at := left + Vector2(0, r * lift * 1.6)
		out += "<path fill=\"%s\" d=\"%s\"/><path fill=\"%s\" d=\"%s\"/>" % [
			fill, _box(Rect2(at - Vector2(r, arm), Vector2(r, arm) * 2), r * 0.1), fill, _box(Rect2(at - Vector2(arm, r), Vector2(arm, r) * 2), r * 0.1)]
	out += _circle(left, r * 0.2, "#" + Color(c[4]).darkened(0.18).to_html(false))
	for way: float in [-1.0, 1.0]:
		var at := right + Vector2(r * 0.52 * way, -r * 0.4 * way)
		out += _circle(at, r * 0.5, c[1], "opacity=\"0.35\"") + _circle(at + Vector2(0, r * 0.06), r * 0.4, "#000000", "opacity=\"0.35\"")
		out += _circle(at, r * 0.4, c[3]) + _circle(at - Vector2(r * 0.1, r * 0.12), r * 0.16, "#FFFFFF", "opacity=\"0.14\"")
	# Slits of the speaker.
	for i in 5:
		var x := right.x - r * 0.7 + i * r * 0.34
		out += "<path stroke=\"%s\" stroke-width=\"%.1f\" stroke-linecap=\"round\" d=\"M%.1f %.1fL%.1f %.1f\"/>" % [c[1], r * 0.11, x + r * 0.22, size.y * 0.78, x - r * 0.06, size.y * 0.78 + r * 0.66]
	return out


static func _tv(c: Array, size: Vector2i, w: Rect2) -> String:
	var u := size.y / 100.0
	var out := "<defs>%s%s</defs>" % [_fade("b", c[2], c[0]), _fade("l", "#26252B", "#3A3942")]
	out += _around(Rect2(Vector2.ZERO, size), 0, w, 3 * u, "url(#b)")
	out += "<path fill=\"%s\" fill-rule=\"evenodd\" d=\"%s%s\"/>" % [c[1], _box(Rect2(w).grow(4.4 * u), 6.5 * u), _box(w, 3 * u)]
	out += _around(Rect2(w).grow(3.8 * u), 6 * u, w, 3 * u, "url(#l)")
	out += "<path fill=\"none\" stroke=\"#0D0C10\" stroke-width=\"%.1f\" d=\"%s\"/>" % [0.6 * u, _box(Rect2(w).grow(0.1 * u), 3 * u)]
	var side := w.position.x - 4.4 * u
	if side < 7 * u:
		return out
	var right := Vector2(size.x - side / 2, size.y * 0.24)
	var r := minf(side * 0.24, 6 * u)
	for i in 2:
		var at := right + Vector2(0, i * r * 2.7)
		out += _circle(at, r * 1.2, "#2A2622") + _circle(at, r, "#D9D3C7") + _circle(at, r * 0.72, "#BDB6A8")
		out += "<path stroke=\"#4A463E\" stroke-width=\"%.1f\" stroke-linecap=\"round\" d=\"M%.1f %.1fL%.1f %.1f\"/>" % [r * 0.16, at.x, at.y, at.x + r * (0.34 if i == 0 else -0.4), at.y - r * 0.5]
	for x: float in [side / 2, size.x - side / 2]:
		for i in 9:
			var y := size.y * 0.56 + i * 3.4 * u
			out += "<path stroke=\"%s\" stroke-width=\"%.1f\" stroke-linecap=\"round\" d=\"M%.1f %.1fH%.1f\"/>" % [c[1], 1.1 * u, x - side * 0.28, y, x + side * 0.28]
	return out


## Soft dots in one colour on both sides of the picture.
static func _dots(colour: String, size: Vector2i, w: Rect2) -> String:
	var u := size.y / 100.0
	var c := Color(colour)
	var out := "<defs>%s</defs>" % _fade("b", "#" + c.darkened(0.45).to_html(false), "#" + c.darkened(0.62).to_html(false))
	out += _around(Rect2(Vector2.ZERO, size), 0, w, 0, "url(#b)")
	var side := w.position.x - 1.2 * u
	# Whole dots only: as many as fit, spread evenly.
	var across := maxi(1, int(side / (5.6 * u)))
	var step := side / across
	var down := roundi(size.y / (step * 0.87))
	for row in down:
		var even := row % 2 == 0
		for i in across if even else across - 1:
			var x := (i + (0.5 if even else 1.0)) * step
			for at: float in [x, size.x - x]:
				out += _circle(Vector2(at, (row + 0.5) * size.y / down), step * 0.2, "#" + c.to_html(false), "opacity=\"0.42\"")
	for x: float in [w.position.x - 0.6 * u, w.end.x + 0.6 * u]:
		out += "<path stroke=\"#000000\" stroke-opacity=\"0.35\" stroke-width=\"%.1f\" d=\"M%.1f 0V%d\"/>" % [1.2 * u, x, size.y]
	return out
