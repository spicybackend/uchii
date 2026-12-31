class_name GameFacts
## What the lists say about a game, in words.

const COVERS := {"own": "Cover chosen by you", "steamgriddb": "Cover from SteamGridDB", "libretro": "Cover from libretro", "server": "Cover from your server", "store": "Cover from the store", "": "No cover yet"}
const PARTS := {"cover": "cover", "hero": "banner", "logo": "logo"}


## Where the cover comes from, one of COVERS. `from_server`: the one Uchii
## keeps for this ROM came along from the player's server.
static func cover_from(g: Game, from_server := false) -> String:
	if g.square != "":
		return "steamgriddb" if is_fetched(g) else "own"
	if g.cover == "":
		return ""
	return "store" if g.store != "rom" else "server" if from_server else "libretro"


## Its square cover was fetched by Uchii, not chosen by the player.
static func is_fetched(g: Game) -> bool:
	return g.square.get_file().get_basename() == "auto"


static func has_chosen(g: Game) -> bool:
	return g.square != "" and not is_fetched(g)


static func has_cover(g: Game) -> bool:
	return g.cover != "" or g.square != ""


## The parts of its artwork that are not here, as words.
static func missing_art(g: Game) -> Array[String]:
	var out: Array[String] = []
	for part: String in PARTS:
		if g.get(part) == "" and not (part == "cover" and g.square != ""):
			out.append(PARTS[part])
	return out


## "3.5 h played, yesterday"
static func played(g: Game, now := int(Time.get_unix_time_from_system()), offset := offset_now()) -> String:
	var out := g.playtime_text()
	return out if g.last_played <= 0 else "%s, %s" % [out, g.last_played_text(now, offset).trim_prefix("Played ")]


## In minutes, as Game wants it.
static func offset_now() -> int:
	return Time.get_time_zone_from_system().bias


static func never_played(g: Game) -> bool:
	return g.minutes <= 0 and g.last_played <= 0


## Full sentences from parts, without the empty ones.
static func sentences(parts: Array) -> String:
	return " ".join(parts.filter(func(p: String) -> bool: return p != "").map(func(p: String) -> String: return p if p.right(1) in [".", "?", "!"] else p + "."))


## One line from parts, without the empty ones. Only the first keeps its capital.
static func commas(parts: Array) -> String:
	var out := parts.filter(func(p: String) -> bool: return p != "")
	for i in range(1, out.size()):
		out[i] = out[i].left(1).to_lower() + out[i].substr(1)
	return ", ".join(out)


## "no banner and no logo"
static func none_of(parts: Array[String]) -> String:
	return "" if parts.is_empty() else ("No " + " or ".join(parts))
