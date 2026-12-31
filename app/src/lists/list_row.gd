class_name ListRow
extends RefCounted
## What one row of a long list says. It is made when the row comes into sight,
## so a list can have thousands. It knows nothing about games in particular: a
## list of save files can use it too.

var title := ""
## The second line.
var below := ""
## For the bottom of the page, while the player is on this row.
var says := ""
## The picture in front: that of a game, else a system's own shape, else an
## icon.
var game: Game
var system := ""
var icon := ""
## At the end: something small in words, a value with its icon, and more icons.
var note := ""
var value := ""
var value_icon := ""
var marks: Array[String] = []
## How far it is on its way here, 0 to 1, or CloudMark.NOT_COMING.
var progress := CloudMark.NOT_COMING


## Two rows that look the same have the same one, but for the ring that fills.
func look() -> Array:
	return [title, below, system, icon, note, value, value_icon, marks, progress >= 0.0]
