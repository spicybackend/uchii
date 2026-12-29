class_name RommDiscs
## A game of several discs shows once when a list of them is beside them, and
## the emulator can change the disc then. Most servers have no such list, so
## Uchii writes one after the download.

## Systems whose emulators here read a list.
const FOR: Array[String] = ["psx", "segacd", "saturn", "dreamcast", "gc", "wii"]
## What a disc can be, the best first: a sheet stands for the files it names.
const KINDS: Array[String] = ["cue", "gdi", "ccd", "mds", "toc", "chd", "cdi", "rvz", "gcm", "iso", "ciso", "gcz", "wia", "pbp"]

static var _disc := RegEx.create_from_string("(?i)[(\\[](?:disc|disk|cd)[ _-]?(\\d+|[a-h])\\b")


## `[file name, text]`, or empty when `g` needs none.
static func list_for(g: RommGame) -> Array:
	var name_ := g.name_there + ".m3u"
	if not g.in_folder or g.system not in FOR or name_.to_utf8_buffer().size() > 255:
		return []
	var paths := g.files.map(func(f: Array) -> String: return f[1])
	if paths.any(func(p: String) -> bool: return p.get_extension().to_lower() == "m3u"):
		return []
	for kind in KINDS:
		var discs := {}
		for p: String in paths:
			var m := _disc.search(p) if not p.contains("/") and p.get_extension().to_lower() == kind else null
			if m:
				discs[m.get_string(1).to_lower()] = p
		if discs.size() > 1:
			var order := discs.keys()
			order.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
			return [name_, "\n".join(order.map(func(k: String) -> String: return discs[k])) + "\n"]
	return []
