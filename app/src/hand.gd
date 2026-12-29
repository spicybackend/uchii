class_name Hand
## Draws the pointer: a hand in a glove, with the line and glow of the ring round
## a tile. It is made from a few round shapes, so it is sharp at every size.

## The room it takes, with its glow, and the tip of the finger in that.
const SIZE := Vector2(94, 96)
const TIP := Vector2(17, 15)
const LINE := 3.6
const GLOW := 9.0
const STEPS := 12
## How far it leans to the left, in degrees.
const LEAN := -30
## A mouse pointer cannot be larger than this.
const MOST := 256.0
## White in the dark too: a dark hand is lost on most pictures.
const GLOVE := Color("#FFFDFB")

## The hand upright, with the tip of its finger at 0, 0: down the finger that
## points, over three that are bent, round the wrist, and up the thumb that lies
## against the palm.
const SHAPE := "M-5.8 5.8 A5.8 5.8 0 0 1 5.8 5.8 V27 " \
	+ "C7 22.8 15.8 22.8 16.9 30 C18.4 25.2 26 25.8 27 33 C29.4 28.8 36.6 30.8 36.6 38 V59.5 C36.6 66.5 30.2 67.6 29.2 73 " \
	+ "C28.8 76.4 27.4 78 24.6 78 H3.4 C0.6 78 -0.8 76.4 -1.2 73 C-2.2 67.6 -14.2 66 -14.2 56.5 V46.5 C-14.2 40.5 -10.4 37 -5.8 36 Z"
## Between the bent fingers, and beside the thumb.
const FOLDS := "M5.8 27 V39 M16.9 30 V39.5 M27 33 V40 M-5.8 36 V47"


static func svg(accent: Color, line: Color, scale: float) -> String:
	var out := "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"%d\" height=\"%d\" viewBox=\"0 0 %d %d\">" % [roundi(SIZE.x * scale), roundi(SIZE.y * scale), SIZE.x, SIZE.y]
	# White at the fingers, and a little of the accent towards the wrist.
	out += "<defs><linearGradient id=\"g\" gradientUnits=\"userSpaceOnUse\" x1=\"8\" y1=\"36\" x2=\"14\" y2=\"78\">"
	out += "<stop offset=\"0\" stop-color=\"#%s\"/><stop offset=\"1\" stop-color=\"#%s\"/></linearGradient></defs>" % [GLOVE.to_html(false), accent.lerp(GLOVE, 0.5).to_html(false)]
	out += "<g transform=\"translate(%s %s) rotate(%d)\" stroke-linejoin=\"round\" stroke-linecap=\"round\">" % [TIP.x, TIP.y, LEAN]
	# Many thin layers, as not every program that draws SVG can blur. Each is a
	# little weaker further out, so the glow has no edge.
	for i in STEPS:
		out += _path(SHAPE, "none", line, (LINE + GLOW * (STEPS - i) / STEPS) * 2, 0.012 + 0.006 * i)
	out += _path(SHAPE, "none", line, LINE * 2, 1.0)
	out += _path(SHAPE, "url(#g)", line, 0, 1.0)
	out += _path(FOLDS, "none", line, 2.2, 1.0)
	return out + "</g></svg>"


static func _path(d: String, inside: String, line: Color, wide: float, seen: float) -> String:
	var round_ := " stroke=\"#%s\" stroke-width=\"%.2f\" stroke-opacity=\"%.3f\"" % [line.to_html(false), wide, seen] if wide > 0 else ""
	return "<path d=\"%s\" fill=\"%s\"%s/>" % [d, inside, round_]


static func picture(accent: Color, line: Color, scale: float) -> Image:
	var i := Image.new()
	return i if i.load_svg_from_string(svg(accent, line, scale)) == OK else null
