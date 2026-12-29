class_name Hand
## Draws the pointer: a hand in a glove, with the line and glow of the ring round
## a tile. It is made from a few round shapes, so it is sharp at every size.

## The room it takes, with its glow, and the tip of the finger in that.
const SIZE := Vector2(90, 96)
const TIP := Vector2(31, 17)
const LINE := 3.4
const GLOW := 9.0
const STEPS := 12
## A mouse pointer cannot be larger than this.
const MOST := 256.0
## White in the dark too: a dark hand is lost on most pictures.
const GLOVE := Color("#FFFDFB")

## The outside of the hand in one path, so that its line goes round all of it:
## the finger that points, three that are bent, the palm and the thumb.
const SHAPE := "M18 18 a7 7 0 0 1 14 0 V50 H18 Z " \
	+ "M31 36.5 a6.2 6.2 0 0 1 12.4 0 V56 H31 Z M42 39 a6 6 0 0 1 12 0 V56 H42 Z M52.6 43 a5.6 5.6 0 0 1 11.2 0 V54 H52.6 Z " \
	+ "M18 42 H63.8 V53 a15 13 0 0 1 -15 13 H35 a17 17 0 0 1 -17 -17 Z " \
	+ "M23 60 L6.6 45.4 a6.1 6.1 0 0 1 8.1 -9.1 L30 49 Z"
const CUFF := "M29 66 H54 a4.5 4.5 0 0 1 4.5 4.5 a4.5 4.5 0 0 1 -4.5 4.5 H29 a4.5 4.5 0 0 1 -4.5 -4.5 a4.5 4.5 0 0 1 4.5 -4.5 Z"
## Between the bent fingers.
const FOLDS := "M31.4 34 V49 M42.7 37 V49.5 M53.3 41 V49.5"


static func svg(accent: Color, line: Color, scale: float) -> String:
	var out := "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"%d\" height=\"%d\" viewBox=\"0 0 %d %d\">" % [roundi(SIZE.x * scale), roundi(SIZE.y * scale), SIZE.x, SIZE.y]
	out += "<g transform=\"translate(%s %s) rotate(-9 25 11)\" stroke-linejoin=\"round\" stroke-linecap=\"round\">" % [TIP.x - 25, TIP.y - 11]
	# Many thin layers, as not every program that draws SVG can blur. Each is a
	# little weaker further out, so the glow has no edge.
	for i in STEPS:
		out += _path(SHAPE + " " + CUFF, "none", line, (LINE + GLOW * (STEPS - i) / STEPS) * 2, 0.012 + 0.006 * i)
	out += _path(SHAPE + " " + CUFF, "none", line, LINE * 2, 1.0)
	out += _path(CUFF, accent.lerp(GLOVE, 0.55), line, 0, 1.0)
	out += _path(SHAPE, GLOVE, line, 0, 1.0)
	# Where the glove meets the cuff.
	out += _path("M32 66 H51", "none", line, 2.6, 1.0)
	out += _path(FOLDS, "none", line, 2.4, 1.0)
	return out + "</g></svg>"


static func _path(d: String, fill: Variant, line: Color, wide: float, seen: float) -> String:
	var inside: String = "#" + fill.to_html(false) if fill is Color else fill
	var round_ := " stroke=\"#%s\" stroke-width=\"%.2f\" stroke-opacity=\"%.3f\"" % [line.to_html(false), wide, seen] if wide > 0 else ""
	return "<path d=\"%s\" fill=\"%s\"%s/>" % [d, inside, round_]


static func picture(accent: Color, line: Color, scale: float) -> Image:
	var i := Image.new()
	return i if i.load_svg_from_string(svg(accent, line, scale)) == OK else null
