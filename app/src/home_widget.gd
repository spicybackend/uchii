class_name HomeWidget
extends RefCounted
## One widget the player put on the home screen: what it is, never how it
## looks. Each theme draws it in its own way.

const KINDS := {
	"resume": {"name": "Continue playing", "icon": "play", "sizes": ["S", "M", "L"], "size": "M"},
	"most_played": {"name": "Most played", "icon": "trophy", "sizes": ["M", "L"], "size": "L"},
	"play_time": {"name": "Play time", "icon": "chart-bar", "sizes": ["S", "M", "L"], "size": "M"},
	"days": {"name": "Play calendar", "icon": "calendar-blank", "sizes": ["S", "M", "L", "XL"], "size": "M"},
	"clock": {"name": "Clock", "icon": "clock", "sizes": ["S", "M", "L"], "size": "M"},
	"achievements": {"name": "Achievements", "icon": "medal", "sizes": ["M", "L"], "size": "L"},
	"retro": {"name": "RetroAchievements", "icon": "game-controller", "sizes": ["M", "L"], "size": "L"},
	"photo": {"name": "Photo frame", "icon": "image", "sizes": ["M", "L"], "size": "L"},
	"battery": {"name": "Battery", "icon": "battery-high", "sizes": ["S"], "size": "S", "tint": "mint"},
	"surprise": {"name": "Surprise me", "icon": "dice-five", "sizes": ["S"], "size": "S", "tint": "butter"},
}
const SIZE_NAMES := {"S": "Small", "M": "Wide", "L": "Large", "XL": "Extra wide"}
## Names, not colours: each theme has its own shade for each.
const TINTS: Array[String] = ["plain", "peach", "butter", "mint", "sky"]

var kind := ""
var size := "M"
var tint := "plain"
## How far back it goes, one of PlayDays.TIMES. Until the player chooses it is
## "", and each size shows what suits it.
var time := ""
## Its top left cell, by how many rows the grid has.
var cells := {}


static func make(what: String, at := {}, color := "") -> HomeWidget:
	var w := HomeWidget.new()
	w.kind = what
	w.size = KINDS[what].size
	w.tint = color if color != "" else KINDS[what].get("tint", "plain")
	w.cells = at
	return w


static func first_ones() -> Array[HomeWidget]:
	return [make("resume", {2: Vector2i(0, 0)}), make("most_played", {2: Vector2i(4, 0)}), make("clock", {2: Vector2i(6, 0)}, "peach")]


## From the settings file. Null when it makes no sense.
static func read(from: Variant) -> HomeWidget:
	if not from is Dictionary or not KINDS.has(from.get("kind")):
		return null
	var w := make(from.kind)
	if from.get("size") in KINDS[w.kind].sizes:
		w.size = from.size
	if from.get("tint") in TINTS:
		w.tint = from.tint
	if w.has_times() and from.get("time") is String and PlayDays.TIMES.has(from.time):
		w.time = from.time
	var at: Variant = from.get("cells")
	if at is Dictionary:
		for rows: Variant in at:
			if rows is int and at[rows] is Vector2i:
				w.cells[rows] = at[rows]
	return w


func write() -> Dictionary:
	var out := {"kind": kind, "size": size, "tint": tint, "cells": cells}
	if time != "":
		out["time"] = time
	return out


func title() -> String:
	return KINDS[kind].name


func can_resize() -> bool:
	return KINDS[kind].sizes.size() > 1


func next_size() -> void:
	var all: Array = KINDS[kind].sizes
	size = all[(all.find(size) + 1) % all.size()]


func has_times() -> bool:
	return kind == "days"


## The one it shows: the chosen one, or the nearest that this size can show.
func time_shown() -> String:
	return PlayDays.fitting(time, size)


func next_time() -> void:
	var all: Array = PlayDays.FITS[size]
	time = all[(all.find(time_shown()) + 1) % all.size()]


func next_tint() -> void:
	tint = TINTS[(TINTS.find(tint) + 1) % TINTS.size()]


## Where it wants to be. A number of rows it was never placed in takes the
## same spot on the screen as one it was.
func wanted(rows: int) -> Vector2i:
	if cells.has(rows):
		return cells[rows]
	for other: int in cells:
		return Vector2i(roundi(cells[other].x * float(rows) / other), roundi(cells[other].y * float(rows) / other))
	return Vector2i.ZERO
