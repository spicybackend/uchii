class_name DisplayChoice
extends RefCounted
## What the player chose on the Display page for one game: for the game itself
## and for all games of its system. The page and Uchii both have one, as the page
## is a program of its own, see PanelWindow.

const FOR_GAME := "display/for_game"
const FOR_SYSTEM := "display/for_system"

var choice := ""
var system := ""
## `{ option: value }` each. `base` is what there is without any choice, `now`
## what the running emulator has, with null when nobody can say.
var own := {}
var every := {}
var base := {}
var now := {}
## The options that change while the game runs.
var live: Array = []
## The options that do nothing for this game, and why.
var out: Array = []
var why := ""


static func for_game(with: String, game: Game) -> DisplayChoice:
	var c := DisplayChoice.new()
	c.choice = with
	c.system = game.system
	c.own = _good(with, _read(FOR_GAME, game.key(), with))
	c.every = _good(with, _read(FOR_SYSTEM, game.system, with))
	return c


static func _read(where: String, key: String, with: String) -> Variant:
	var its: Variant = Prefs.read(where).get(key)
	return its.get(Emulators.program_of(with)) if its is Dictionary else null


## Only what there is now: a later version may know other values.
static func _good(with: String, d: Variant) -> Dictionary:
	var good := {}
	for o in DisplayOptions.of(with):
		if d is Dictionary and d.get(o.id) is String and DisplayOptions.has(o, d[o.id]):
			good[o.id] = d[o.id]
	return good


func save(game: Game) -> void:
	_write(FOR_GAME, game.key(), own)
	_write(FOR_SYSTEM, game.system, every)


func _write(where: String, key: String, what: Dictionary) -> void:
	var all: Dictionary = Prefs.read(where).duplicate(true)
	var program := Emulators.program_of(choice)
	var its: Dictionary = all.get(key, {}) if all.get(key) is Dictionary else {}
	var to: Dictionary = its.get(program, {}).duplicate() if its.get(program) is Dictionary else {}
	# Those of another core stay.
	for o in DisplayOptions.of(choice):
		to.erase(o.id)
	to.merge(what)
	its = its.duplicate()
	if to.is_empty():
		its.erase(program)
	else:
		its[program] = to
	if its.is_empty():
		all.erase(key)
	else:
		all[key] = its
	if all != Prefs.read(where):
		Prefs.write(where, all)


# ---- on the page


func options() -> Array[Dictionary]:
	return DisplayOptions.of(choice).filter(func(o: Dictionary) -> bool: return o.id not in out)


## `for_all`: as it is for all games of the system.
func value(id: String, for_all := false) -> Variant:
	if not for_all and own.has(id):
		return own[id]
	return every.get(id, base.get(id))


## What was there already is no choice.
func choose(id: String, to: String, for_all: bool) -> void:
	if for_all:
		every.erase(id)
		# This game is one of them, and the player looks at it.
		own.erase(id)
		if base.get(id) != to:
			every[id] = to
	else:
		own.erase(id)
		if value(id) != to:
			own[id] = to


## All that is chosen for the game, from both.
func applied() -> Dictionary:
	return every.merged(own, true)


func reset(for_all: bool) -> void:
	(every if for_all else own).clear()


## Something is chosen that the running game does not have yet.
func waits() -> bool:
	return options().any(func(o: Dictionary) -> bool: return o.id not in live and value(o.id) != now.get(o.id))


## Short, for the row that leads here.
func summary() -> String:
	var words := PackedStringArray()
	for o in options():
		if not (o.id == "effect" or DisplayOptions.is_sharpness(o)):
			continue
		var v: Variant = now.get(o.id) if o.id in live else value(o.id)
		if v == null or (o.id == "effect" and v == ""):
			continue
		var w := DisplayOptions.words(o, v).get_slice(",", 0)
		if o.id == "effect" and w == "None":
			continue
		words.append(w)
	if words.is_empty():
		for o in options().slice(0, 1):
			var v: Variant = now.get(o.id) if o.id in live else value(o.id)
			return DisplayOptions.words(o, v) if v != null and o.id != "effect" else ""
	# Sharpness first, in whatever order the page has them.
	var parts := Array(words)
	parts.sort_custom(func(a: String, b: String) -> bool: return a[0].is_valid_int() and not b[0].is_valid_int())
	for i in range(1, parts.size()):
		parts[i] = parts[i] if parts[i] == "Old TV" else str(parts[i]).to_lower()
	return ", ".join(parts)


# ---- between the page and Uchii


func to_words() -> Dictionary:
	return {"choice": choice, "system": system, "own": own, "every": every, "base": base, "now": now, "live": live, "out": out, "why": why}


static func from_words(d: Variant) -> DisplayChoice:
	var c := DisplayChoice.new()
	if not d is Dictionary:
		return c
	c.choice = StoreFiles.text(d, "choice")
	c.system = StoreFiles.text(d, "system")
	c.own = _good(c.choice, d.get("own"))
	c.every = _good(c.choice, d.get("every"))
	c.base = d.base if d.get("base") is Dictionary else {}
	c.now = d.now if d.get("now") is Dictionary else {}
	c.live = d.live if d.get("live") is Array else []
	c.out = d.out if d.get("out") is Array else []
	c.why = StoreFiles.text(d, "why")
	return c


## The page says all it has each time, so a lost line does no harm.
func take(d: Dictionary) -> void:
	own = _good(choice, d.get("own"))
	every = _good(choice, d.get("every"))
