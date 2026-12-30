class_name SettingsGroup
extends RefCounted
## One group on the left of the settings, and the rows in it. A new setting is
## one more row in one of these; a new group is one more of these, see
## SettingsDesk.

var id := ""
var name := ""
var icon := ""
## What is in it, in a few words.
var about := ""

var _tools: SettingsTools


func _init(tools: SettingsTools) -> void:
	_tools = tools


## Asked again after every change. A group without rows is not shown.
func rows() -> Array[SettingRow]:
	return []


## How many things in it wait for the player. Asked often, so it has to be
## quick.
func needs() -> int:
	return 0


## There is news in it that nobody has to do anything about.
func is_new() -> bool:
	return false
