class_name SetupPart
extends Node
## One step of the setup: what it says, and its cards. The same part is a step
## of SetupWalk and, smaller, the right side of SetupAgain.

## Something differs that nobody else tells the page about.
signal changed
## To the next step.
signal done

## Where the small one goes, and how much room is above its title.
const PAD := 18.0
const TITLE := 46.0

var desk: SetupDesk
## The page it is drawn on.
var on: SetupLayer
## It is the side of a page and not a page of its own.
var is_small := false
## The player is in it. A small one that is only looked at does nothing yet: no
## page for the phone, and no question to Flathub.
var is_open := true:
	set(to):
		if to != is_open:
			is_open = to
			_opened()
## One of SetupStart.STEPS.
var id := ""


func _init(id_: String, from: SetupDesk) -> void:
	id = id_
	desk = from


func _opened() -> void:
	pass


func title() -> String:
	return ""


func sub() -> String:
	return ""


## Everything it shows that can change.
func look() -> Array:
	return []


func draw() -> void:
	pass


## The same in the card at the side, `at` without its edge and title.
func draw_small(_at: Rect2) -> void:
	pass


## The buttons below, the last one has the ring: `{ id, text, icon, main }`.
func buttons() -> Array:
	return [{"id": "next", "text": SetupWords.NEXT, "main": true}]


## One of them was pressed.
func pressed_button(_button: String) -> void:
	done.emit()


## Where the ring starts, `[place, item]`.
func start() -> Array:
	return ["buttons", buttons()[-1].id]


## True when `place` was something only this part knows how to use.
func did(_place: SetupPlace, _by: int) -> bool:
	return false


## Words for the button that confirms, for one of its own places.
func does(place: SetupPlace) -> String:
	return place.does()


## Hints only this part has.
func hints() -> Array:
	return []


## A button of the controller. True when it was for this part.
func press(_action: String) -> bool:
	return false


## A card with rows at a place on the page.
func card(place: String, rows: Array[SettingRow], at: Rect2, radius := 34.0) -> SetupCard:
	return on._put_place(SetupCard.new(place, rows, at, radius)) as SetupCard


## Only the rows, for the card at the side, which is drawn already.
func plain(place: String, rows: Array[SettingRow], at: Rect2) -> void:
	var c := card(place, rows, at.grow_individual(0, SetupCard.PAD.y, 0, SetupCard.PAD.y))
	c.get_child(0).visible = false


## `share` of the page for the card on the left, the rest for the other.
func halves(share: float, tall: float, top := SetupLayer.TOP, gap := 24.0) -> Array[Rect2]:
	var wide := on._wide() - gap
	var left := roundf(wide * share)
	return [Rect2(SetupLayer.LEFT, top, left, tall), Rect2(SetupLayer.LEFT + left + gap, top, wide - left, tall)]
