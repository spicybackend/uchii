class_name SaveChannel
extends RefCounted
## A channel of RomM: one line of saves for one game.

## Where RomM's own player and RetroArch's cloud keep theirs.
const USUAL := "default"
## Beside it, when that one has saves of another kind of emulator.
const OURS := "Uchii"

var id := ""
var label := ""
## The game file it belongs to, 0 when that is gone.
var file := 0
var made := ""
## What it has now, or null while it is empty.
var now: SaveSnap


## All that are the player's own. Null when the answer makes no sense: one that
## is broken must not look like one that has no saves.
static func read(j: Variant) -> Variant:
	if not j is Array:
		return null
	var out := []
	for one: Variant in j:
		var c := read_one(one)
		if c == null:
			return null
		if StoreFiles.yes(one, "is_own"):
			out.append(c)
	return out


static func read_one(j: Variant) -> SaveChannel:
	if not j is Dictionary or RegEx.create_from_string("^[0-9a-fA-F-]{36}\\z").search(StoreFiles.text(j, "id")) == null:
		return null
	var c := SaveChannel.new()
	c.id = j.id
	c.label = StoreFiles.text(j, "label")
	c.file = RommApi.whole(j.get("rom_file_id"))
	c.made = StoreFiles.text(j, "created_at")
	c.now = SaveSnap.from(j.get("current"))
	return c if c.now or j.get("current") == null else null


## The one to use, or null when one has to be made, with the label `OURS` if
## `is_beside`. `last` is where we were. Every device has to come to the same
## one, so it does not depend on anything only this one knows, except for a
## channel the player gave another name.
static func pick(all: Array, last: String, system: String, core: String) -> Dictionary:
	var named := func(name_: String) -> Array:
		var out := all.filter(func(c: SaveChannel) -> bool: return c.label.to_lower() == name_.to_lower())
		out.sort_custom(func(a: SaveChannel, b: SaveChannel) -> bool: return [a.now == null, a.made, a.id] < [b.now == null, b.made, b.id])
		return out
	for c: SaveChannel in all:
		if c.id == last and c.label.to_lower() not in [USUAL.to_lower(), OURS.to_lower()] and _is_good(c, system, core):
			return {"channel": c, "is_beside": false}
	for name_: String in [OURS, USUAL]:
		for c: SaveChannel in named.call(name_):
			if _is_good(c, system, core):
				return {"channel": c, "is_beside": false}
	return {"channel": null, "is_beside": not named.call(USUAL).is_empty()}


static func _is_good(c: SaveChannel, system: String, core: String) -> bool:
	return c.now == null or c.now.fits(system, core)
