class_name RommSystems
## RomM's names for systems, and ours. RomM has a name for each of about 470
## machines, and the name of the folder the player gave it.

## Names of RomM that are no folder names of ours.
const MORE := {"sega32": "sega32x", "sfam": "snes", "newnintendo3ds": "n3ds"}
## Known here, but Uchii has nothing that could start them, so games on a
## server are not offered.
const HIDDEN: Array[String] = ["switch"]


## Our system, or "" when its games are left out.
static func of(slug: String, folder: String) -> String:
	for name_: String in [slug, folder]:
		var id: String = MORE.get(RomSystems.plain(name_), RomSystems.by_folder(name_))
		if id != "":
			return "" if id in HIDDEN else id
	return ""


## Reads the answer with all platforms: `{ of: { number: system }, systems,
## games }`, the last two for what is left out. Null when it makes no sense.
static func read(json: Variant) -> Variant:
	if not json is Array:
		return null
	var out := {"of": {}, "systems": 0, "games": 0}
	for p: Variant in json:
		if not p is Dictionary or RommApi.whole(p.get("id")) <= 0:
			continue
		var system := of(StoreFiles.text(p, "slug"), StoreFiles.text(p, "fs_slug"))
		var count := maxi(0, RommApi.whole(p.get("rom_count")))
		out.of[RommApi.whole(p.id)] = system
		if system == "" and count > 0:
			out.systems += 1
			out.games += count
	return out
