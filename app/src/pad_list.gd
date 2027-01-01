class_name PadList
## The controllers that are connected, and those with a choice of their own. The
## handheld itself is not among them.

const VALVE := 0x28de
## Two lines of a name do not fit anywhere.
const LONGEST := 26


## `[{ id, name, is_here }]`, each kind once, as two of the same share a choice.
## `has_handheld`: see PadWatch.pads.
static func all(has_handheld: bool) -> Array:
	var out := []
	for pad: Dictionary in _connected(has_handheld):
		if pad.id != "" and not out.any(func(o: Dictionary) -> bool: return o.id == pad.id):
			out.append({"id": pad.id, "name": nice(pad.name), "is_here": true})
	var kept: Dictionary = Prefs.read(UchiiButton.PADS)
	for id: Variant in kept:
		if kept[id] is Dictionary and not out.any(func(o: Dictionary) -> bool: return o.id == str(id)):
			out.append({"id": str(id), "name": str(kept[id].get("name", "Controller")), "is_here": false})
	return out


static func _connected(has_handheld: bool) -> Array:
	if OS.get_name() == "Linux":
		return PadWatch.connected(has_handheld)
	return Input.get_connected_joypads().map(func(device: int) -> Dictionary:
		var about := Input.get_joy_info(device)
		return {"id": id_of(int(about.get("vendor_id", 0)), int(about.get("product_id", 0))), "name": Input.get_joy_name(device)})


## "" when nobody says who made it.
static func id_of(vendor: int, product: int) -> String:
	return "%04x:%04x" % [vendor, product] if vendor > 0 else ""


## Some say their maker twice, and that they are a controller.
static func nice(name: String) -> String:
	var words := name.strip_edges().split(" ", false)
	if words.size() > 1 and words[0].to_lower() == words[1].to_lower():
		words.remove_at(0)
	var out := " ".join(words)
	for end: String in [" for PC", " Controller", " Wireless", " Gamepad"]:
		if out.length() > end.length() + 6:
			out = out.trim_suffix(end)
	if out == "":
		return "Controller"
	return out if out.length() <= LONGEST else out.left(LONGEST - 1).strip_edges() + "…"
