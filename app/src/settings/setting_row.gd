class_name SettingRow
extends RefCounted
## One row of the settings: what it says, and what it does. The rows are made
## again after every change, so nothing is remembered in here.

## HEAD is only a heading. SWITCH is on or off. CHOICE changes in its place.
## PAGE opens another page. ACTION does something. FACT only says something.
## TICK takes part in what a button of the page does, or not.
enum Kind { HEAD, SWITCH, CHOICE, PAGE, ACTION, FACT, TICK }

var kind := Kind.ACTION
## The same for the same row each time, so that the player stays on it.
var id := ""
var icon := ""
var text := ""
var value := ""
## A second line.
var below := ""
## For the bottom of the page, while the player is on this row.
var says := ""
## SWITCH and TICK: whether it is on.
var on := false
## CHOICE: their names, and which one it is now.
var choices: Array = []
var at := 0
## What the row does. For a CHOICE it gets the number of the new one.
var act := Callable()
## How many things in here wait for the player, and what to show for them: ""
## for the number.
var needs := 0
var mark := ""
## News that nobody has to do anything about.
var is_new := false
## A round sign instead of the icon, see StatusPill.badge.
var sign := ""
## Stands apart from the rows above.
var apart := false


static func head(text_: String) -> SettingRow:
	return _make(Kind.HEAD, "", "", text_, "", Callable(), "")


static func toggle(id_: String, icon_: String, text_: String, on_: bool, act_: Callable, says_ := "") -> SettingRow:
	var r := _make(Kind.SWITCH, id_, icon_, text_, "", act_, says_)
	r.on = on_
	return r


static func tick(id_: String, icon_: String, text_: String, on_: bool, act_: Callable, says_ := "") -> SettingRow:
	var r := _make(Kind.TICK, id_, icon_, text_, "", act_, says_)
	r.on = on_
	return r


static func choice(id_: String, icon_: String, text_: String, all: Array, now: int, act_: Callable, says_ := "") -> SettingRow:
	var r := _make(Kind.CHOICE, id_, icon_, text_, "", act_, says_)
	r.choices = all
	r.at = clampi(now, 0, all.size() - 1)
	r.value = all[r.at]
	return r


static func page(id_: String, icon_: String, text_: String, value_: String, act_: Callable, says_ := "") -> SettingRow:
	return _make(Kind.PAGE, id_, icon_, text_, value_, act_, says_)


static func action(id_: String, icon_: String, text_: String, value_: String, act_: Callable, says_ := "") -> SettingRow:
	return _make(Kind.ACTION, id_, icon_, text_, value_, act_, says_)


static func fact(id_: String, icon_: String, text_: String, value_: String, says_ := "") -> SettingRow:
	return _make(Kind.FACT, id_, icon_, text_, value_, Callable(), says_)


static func _make(kind_: Kind, id_: String, icon_: String, text_: String, value_: String, act_: Callable, says_: String) -> SettingRow:
	var r := SettingRow.new()
	r.kind = kind_
	r.id = id_
	r.icon = icon_
	r.text = text_
	r.value = value_
	r.act = act_
	r.says = says_
	return r


## The player can be on it.
func can_be_on() -> bool:
	return kind != Kind.HEAD


## What confirming does here, for the footer, or "".
func does() -> String:
	if not act.is_valid():
		return ""
	match kind:
		Kind.SWITCH: return "Turn off" if on else "Turn on"
		Kind.TICK: return "Leave out" if on else "Tick"
		Kind.CHOICE: return "Next choice"
		Kind.PAGE: return "Open"
	return "Choose"


func press() -> void:
	if not act.is_valid():
		return
	if kind == Kind.CHOICE:
		turn(1)
	else:
		act.call()


## To the choice before or after. They go round. False when left and right mean
## nothing here.
func turn(by: int) -> bool:
	if kind != Kind.CHOICE or not act.is_valid():
		return false
	act.call(posmod(at + by, choices.size()))
	return true


## Two rows that look the same have the same one.
func look() -> Array:
	return [kind, id, icon, text, value, below, says, on, choices, needs, mark, is_new, sign, apart, act.is_valid()]
