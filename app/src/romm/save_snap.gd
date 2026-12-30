class_name SaveSnap
extends RefCounted
## A snapshot of RomM: a save, the states that were there with it, and which
## device it is from. Everything in it was checked, and what is of no use to
## us is left out.

## RomM's slot for the state Uchii keeps there, beside those of others.
const SLOT := "uchii"

var id := 0
## Who sent it. The name is only for showing.
var device := ""
var by := ""
## Unix time, by the clock of the server.
var at := 0
var save_id := 0
var save_name := ""
var save_size := 0
var save_hash := ""
var shape := ""
## "native", or "neutral" when RomM changed it for itself.
var format := ""
## The core that wrote the save, or what else says who did.
var core := ""
## `{ core: { slot: [number, name, bytes, hash, number of its picture] } }`
var states := {}


## Null when it makes no sense.
static func from(j: Variant) -> SaveSnap:
	if not j is Dictionary or RommApi.whole(j.get("id")) <= 0:
		return null
	var s := SaveSnap.new()
	s.id = RommApi.whole(j.id)
	s.at = time(StoreFiles.text(j, "created_at"))
	if j.get("device") is Dictionary:
		s.device = StoreFiles.text(j.device, "id").left(64)
		s.by = StoreFiles.text(j.device, "name").strip_escapes().strip_edges().left(60)
	var v: Variant = j.get("save")
	if v is Dictionary:
		s.save_id = RommApi.whole(v.get("id"))
		s.save_name = StoreFiles.text(v, "file_name").left(300)
		s.save_size = RommApi.whole(v.get("file_size_bytes"))
		s.save_hash = StoreFiles.text(v, "content_hash").to_lower()
		s.shape = StoreFiles.text(v, "shape")
		s.format = StoreFiles.text(v, "format")
		s.core = StoreFiles.pick([StoreFiles.text(v, "core"), StoreFiles.text(v, "emulator")])
		if s.save_id <= 0 or not is_hash(s.save_hash) or s.save_size <= 0:
			return null
	elif v != null:
		return null
	var all: Variant = j.get("states")
	for c: String in all if all is Dictionary else {}:
		for slot: String in all[c] if all[c] is Dictionary else {}:
			var one: Variant = all[c][slot]
			if not one is Dictionary or RommApi.whole(one.get("id")) <= 0 or not is_hash(StoreFiles.text(one, "content_hash").to_lower()):
				continue
			var shot: Variant = one.get("screenshot")
			if not s.states.has(c):
				s.states[c] = {}
			s.states[c][slot] = [RommApi.whole(one.id), StoreFiles.text(one, "file_name"), RommApi.whole(one.get("file_size_bytes")), one.content_hash.to_lower(), RommApi.whole(shot.get("id")) if shot is Dictionary else 0]
	return s


static func is_hash(text: String) -> bool:
	return text.length() == 32 and text.is_valid_hex_number()


## 0 for what is no time.
static func time(text: String) -> int:
	return int(Time.get_unix_time_from_datetime_string(text.left(19))) if RegEx.create_from_string("^\\d{4}-\\d\\d-\\d\\dT\\d\\d:\\d\\d:\\d\\d").search(text) else 0


## What the save is, in the word SaveUnit has for it. A zip says it in its
## name, as its own hash changes with the clock in it.
func save() -> String:
	if shape == "MULTI":
		return SaveUnit.tagged(save_name)
	return save_hash


## The state for `core_`, if it was made together with the save beside it: RomM
## hands states on to later snapshots, where they belong to another save.
func state_for(core_: String) -> Array:
	var one: Array = states.get(core_, {}).get(SLOT, [])
	if one.is_empty() or one[2] <= 0 or one[2] > SaveUnit.MOST_STATE:
		return []
	return one if SaveUnit.tagged(one[1]) == (save().left(SaveUnit.SHORT) if save_id > 0 else "none") else []


## Whether a game of `system` in our `core_` can go on from here. What another
## kind of emulator wrote is left alone.
func fits(system: String, core_: String) -> bool:
	if save_id == 0:
		# Then only the state could be of use.
		return not state_for(core_).is_empty()
	if format != "native" or save_size > SaveUnit.MOST:
		return false
	if shape == "SINGLE":
		if SaveUnit.end_of(save_name, system) in ["", SaveUnit.CLOCK]:
			return false
	elif shape != "MULTI" or save() == "":
		return false
	return core == core_ or (system not in SaveUnit.PICKY and RomSystems.ALL[system].run.has("ra:" + core))
