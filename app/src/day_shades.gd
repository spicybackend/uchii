class_name DayShades
## The colours of the squares in the widget Play calendar: four strengths of the
## accent colour, told apart by how light they are, so that they also work for
## who sees few colours and where the accent is like the card.

## So much the strongest stands out from the card at least. A pale accent gets a
## deeper last step for that and is itself one of those before.
const STRONGEST := 4.0


## For PlayDays.strength 0 to 4, on a card of the colour `card`.
static func steps(card: Color) -> Array[Color]:
	var none := card.lerp(Look.c.text, 0.1)
	var out: Array[Color] = [none]
	var from := Themes.contrast(none, card)
	var to := maxf(STRONGEST, Themes.contrast(Look.c.accent, card))
	for i in range(1, 5):
		# By the same factor each time: that looks like steps of one size.
		out.append(_standing_out(card, from * pow(to / from, i / 4.0)))
	return out


## The edge of a day before Uchii kept count.
static func unknown(card: Color) -> Color:
	return card.lerp(Look.c.text, 0.13)


## The first colour on the way from the card to the accent, and on to black or
## white, that has this much contrast with the card.
static func _standing_out(card: Color, wanted: float) -> Color:
	var end := Color.BLACK if card.get_luminance() > 0.5 else Color.WHITE
	# The shade for lines keeps a deeper amber warm.
	for part: Array in [[card, Look.c.accent], [Look.c.accent, Look.c.line], [Look.c.line, end]]:
		if Themes.contrast(part[1], card) < wanted - 0.001:
			continue
		var low := 0.0
		var high := 1.0
		for i in 12:
			var mid := (low + high) / 2
			if Themes.contrast(part[0].lerp(part[1], mid), card) < wanted:
				low = mid
			else:
				high = mid
		return part[0].lerp(part[1], high)
	return end
