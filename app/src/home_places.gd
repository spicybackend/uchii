class_name HomePlaces
extends RefCounted
## Where each game sits on the home screen. Nothing moves a game but the
## player: playing, installing or removing one leaves the rest where they are.
##
## Each number of rows has its own arrangement once something was moved there.
## Until then it takes its order from the one arranged last.

const FAR := 5000

## By number of rows: `{ game key: cell }`. Games that are not here at the
## moment, on a card that is out for example, keep their place too.
var _levels := {}
var _last := 0
## Everything as it was before the empty slots were filled, or before a sorted
## home screen became the player's own. "cells": the same for the widgets.
var _before := {}
## `{ game key: the day it was first missed }`. At a start the games of the
## stores are there before the ROMs, so once is not enough: `_missed` has those
## that were not here at the last look.
var _gone := {}
var _missed := {}


## From the settings file; what makes no sense is left out.
static func read(from: Variant) -> HomePlaces:
	var p := HomePlaces.new()
	if from is Dictionary:
		p._set_all(from)
		var gone: Variant = from.get("gone")
		for key: Variant in gone if gone is Dictionary else {}:
			if key is String and gone[key] is String:
				p._gone[key] = gone[key]
		var before: Variant = from.get("before")
		if before is Dictionary and not before.is_empty():
			var b := HomePlaces.new()
			b._set_all(before)
			p._before = b._all()
			if _are_cells(before.get("cells")):
				p._before.cells = before.cells
	return p


static func _are_cells(from: Variant) -> bool:
	return from is Array and from.all(func(one: Variant) -> bool:
		return one is Dictionary and one.keys().all(func(k: Variant) -> bool: return k is int and one[k] is Vector2i))


func write() -> Dictionary:
	var out := _all()
	out.before = _before
	out.gone = _gone.duplicate()
	return out


func _all() -> Dictionary:
	return {"levels": _levels.duplicate(true), "last": _last}


func _set_all(from: Dictionary) -> void:
	_levels = {}
	_last = 0
	var levels: Variant = from.get("levels")
	if not levels is Dictionary:
		return
	for rows: Variant in levels:
		if not (rows is int and rows >= 1 and rows <= 3 and levels[rows] is Dictionary):
			continue
		var level := {}
		for key: Variant in levels[rows]:
			var at: Variant = levels[rows][key]
			if key is String and at is Vector2i and at.x >= 0 and at.x < FAR and at.y >= 0 and at.y < rows:
				level[key] = at
		if not level.is_empty():
			_levels[rows] = level
	var last: Variant = from.get("last")
	_last = last if _levels.has(last) else 0 if _levels.is_empty() else _levels.keys()[0]


func is_empty() -> bool:
	return _levels.is_empty()


func has(rows: int) -> bool:
	return _levels.has(rows)


func of(rows: int) -> Dictionary:
	return _levels.get(rows, {})


## The order to lay `keys` out in where nothing was arranged yet, as numbers.
func order(keys: Array[String]) -> Array[int]:
	var known: Dictionary = of(_last)
	var out: Array[int] = []
	out.assign(range(keys.size()).filter(func(n: int) -> bool: return known.has(keys[n])))
	out.sort_custom(func(a: int, b: int) -> bool: return HomeLayout.before(known[keys[a]], known[keys[b]]))
	for n in keys.size():
		if not known.has(keys[n]):
			out.append(n)
	return out


## Notes where the games are now, after the player moved something.
func keep(rows: int, now: Dictionary) -> void:
	var level: Dictionary = of(rows).duplicate()
	level.merge(now, true)
	_levels[rows] = level
	_last = rows
	_before = {}


## Gives games that have no place yet the one they got, and notes which ones are
## not here. Returns whether anything is new.
func add_new(rows: int, now: Dictionary, today := Time.get_date_string_from_system()) -> bool:
	var level: Dictionary = of(rows)
	var changed := false
	for key: String in now:
		if not level.has(key):
			level[key] = now[key]
			changed = true
	for key: String in level:
		if now.has(key):
			_missed.erase(key)
			changed = _gone.erase(key) or changed
		elif _missed.has(key) and not _gone.has(key):
			_gone[key] = today
			changed = true
		else:
			_missed[key] = true
	if changed:
		_levels[rows] = level
	return changed


## Games whose places stay free whatever comes: all but those that were missing
## on an earlier day already.
func expected(rows: int, today := Time.get_date_string_from_system()) -> Array:
	return of(rows).keys().filter(func(key: String) -> bool: return _gone.get(key, today) == today)


## A new arrangement of everything: the other numbers of rows follow it.
func start_over(rows: int, now: Dictionary, cells: Array) -> void:
	if _before.is_empty():
		_before = _all()
		_before.cells = cells
	_levels = {rows: now}
	_last = rows
	_gone = {}
	_missed = {}


func can_undo() -> bool:
	return not _before.is_empty()


## Gives the cells the widgets had.
func undo() -> Array:
	var cells: Array = _before.get("cells", [])
	_set_all(_before)
	_before = {}
	return cells
