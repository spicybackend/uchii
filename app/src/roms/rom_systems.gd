class_name RomSystems
## The systems Uchii knows games of. Folder names, file types and emulators
## follow ES-DE's es_systems.xml (MIT, see packaging/ES-DE-MIT.txt).
##
## `folders`: names for its folder besides its own id, small letters only.
## `types`: files that are a game in such a folder.
## `own`: the types among those that belong to no other system here.
## `run`: what can start its games, the best first, see Emulators.
## `covers`: its folder at thumbnails.libretro.com.
## A system without `run` needs an emulator the player added.

const ALL := {
	"nes": {"name": "Nintendo Entertainment System", "short": "NES", "tint": "peach",
		"folders": ["famicom", "fc", "fds", "famicomdisksystem", "nintendofamilycomputerdisksystem"],
		"types": ["nes", "fds", "unf", "unif", "zip", "7z"], "own": ["nes", "fds", "unf", "unif"],
		"run": ["ra:mesen", "ra:nestopia", "ra:fceumm"], "covers": "Nintendo - Nintendo Entertainment System"},
	"snes": {"name": "Super Nintendo", "short": "SNES", "tint": "sky",
		"folders": ["snesna", "sfc", "superfamicom", "supernes", "supernintendoentertainmentsystem"],
		"types": ["sfc", "smc", "fig", "swc", "bs", "st", "bin", "zip", "7z"], "own": ["sfc", "smc", "fig", "swc"],
		"run": ["ra:snes9x", "ra:bsnes"], "covers": "Nintendo - Super Nintendo Entertainment System"},
	"n64": {"name": "Nintendo 64", "short": "N64", "tint": "mint",
		"folders": ["nintendo64"],
		"types": ["n64", "z64", "v64", "bin", "zip", "7z"], "own": ["n64", "z64", "v64"],
		"run": ["ra:mupen64plus_next", "ra:parallel_n64"], "covers": "Nintendo - Nintendo 64"},
	"gb": {"name": "Game Boy", "short": "GB", "tint": "mint",
		"folders": ["gameboy", "dmg"],
		"types": ["gb", "gbc", "zip", "7z"], "own": ["gb"],
		"run": ["ra:gambatte", "ra:sameboy", "ra:mgba"], "covers": "Nintendo - Game Boy"},
	"gbc": {"name": "Game Boy Color", "short": "GBC", "tint": "butter",
		"folders": ["gameboycolor", "gameboycolour"],
		"types": ["gbc", "gb", "zip", "7z"], "own": ["gbc"],
		"run": ["ra:gambatte", "ra:sameboy", "ra:mgba"], "covers": "Nintendo - Game Boy Color"},
	"gba": {"name": "Game Boy Advance", "short": "GBA", "tint": "sky",
		"folders": ["gameboyadvance"],
		"types": ["gba", "agb", "bin", "zip", "7z"], "own": ["gba", "agb"],
		"run": ["ra:mgba", "ra:gpsp"], "covers": "Nintendo - Game Boy Advance"},
	"nds": {"name": "Nintendo DS", "short": "DS", "tint": "plain",
		"folders": ["ds", "nintendods", "dsi", "nintendodsi"],
		"types": ["nds", "dsi", "zip", "7z"], "own": ["nds", "dsi"],
		"run": ["melonds", "ra:melondsds"], "covers": "Nintendo - Nintendo DS"},
	"n3ds": {"name": "Nintendo 3DS", "short": "3DS", "tint": "peach",
		"folders": ["3ds", "nintendo3ds", "new3ds"],
		"types": ["3ds", "3dsx", "cci", "cxi", "zcci", "zcxi", "z3dsx"], "own": ["3ds", "3dsx", "cci", "cxi", "zcci", "zcxi", "z3dsx"],
		"run": ["ra:azahar", "azahar"], "covers": "Nintendo - Nintendo 3DS"},
	"gc": {"name": "GameCube", "short": "GameCube", "tint": "sky",
		"folders": ["gamecube", "ngc", "gcn", "nintendogamecube"],
		"types": ["iso", "gcm", "gcz", "rvz", "wia", "ciso", "tgc", "dol", "m3u"], "own": ["gcm", "tgc"],
		"run": ["dolphin"], "covers": "Nintendo - GameCube"},
	"wii": {"name": "Wii", "short": "Wii", "tint": "plain",
		"folders": ["nintendowii", "wiiware"],
		"types": ["iso", "wbfs", "rvz", "wia", "gcz", "ciso", "wad", "dol", "m3u"], "own": ["wbfs"],
		"run": ["dolphin"], "covers": "Nintendo - Wii"},
	"wiiu": {"name": "Wii U", "short": "Wii U", "tint": "sky",
		"folders": ["nintendowiiu"],
		"types": ["wua", "wud", "wux", "wuhb", "rpx"], "own": ["wua", "wud", "wux", "wuhb", "rpx"],
		"run": ["cemu"], "covers": "Nintendo - Wii U"},
	"switch": {"name": "Nintendo Switch", "short": "Switch", "tint": "peach",
		"folders": ["nintendoswitch", "nsw"],
		"types": ["nsp", "xci", "nsz", "xcz", "nro"], "own": ["nsp", "xci", "nsz", "xcz", "nro"],
		"run": [], "covers": ""},
	"psx": {"name": "PlayStation", "short": "PS1", "tint": "plain",
		"folders": ["ps1", "ps", "psone", "playstation", "playstation1", "sonyplaystation1"],
		"types": ["cue", "chd", "m3u", "pbp", "iso", "bin", "img", "ccd", "mds", "mdf", "toc", "ecm", "zip", "7z"], "own": [],
		"run": ["ra:mednafen_psx_hw", "ra:pcsx_rearmed", "ra:mednafen_psx"], "covers": "Sony - PlayStation"},
	"ps2": {"name": "PlayStation 2", "short": "PS2", "tint": "sky",
		"folders": ["playstation2"],
		"types": ["iso", "chd", "cso", "zso", "gz", "bin", "img", "mdf", "m3u"], "own": [],
		"run": ["pcsx2"], "covers": "Sony - PlayStation 2"},
	"ps3": {"name": "PlayStation 3", "short": "PS3", "tint": "butter",
		"folders": ["playstation3"],
		"types": ["iso"], "own": [],
		"run": [], "covers": "Sony - PlayStation 3"},
	"psp": {"name": "PlayStation Portable", "short": "PSP", "tint": "mint",
		"folders": ["playstationportable"],
		"types": ["iso", "cso", "chd", "pbp", "elf", "prx"], "own": [],
		"run": ["ppsspp"], "covers": "Sony - PlayStation Portable"},
	"mastersystem": {"name": "Master System", "short": "Master System", "tint": "peach",
		"folders": ["sms", "segamastersystem", "markiii", "mark3"],
		"types": ["sms", "bin", "zip", "7z"], "own": ["sms"],
		"run": ["ra:genesis_plus_gx", "ra:picodrive"], "covers": "Sega - Master System - Mark III"},
	"megadrive": {"name": "Mega Drive", "short": "Mega Drive", "tint": "sky",
		"folders": ["genesis", "md", "segamegadrive", "segagenesis", "megadrivejp", "genesiswide"],
		"types": ["md", "gen", "smd", "bin", "68k", "sgd", "zip", "7z"], "own": ["md", "gen", "smd", "68k", "sgd"],
		"run": ["ra:genesis_plus_gx", "ra:picodrive", "ra:blastem"], "covers": "Sega - Mega Drive - Genesis"},
	"segacd": {"name": "Mega CD", "short": "Mega CD", "tint": "plain",
		"folders": ["megacd", "megacdjp", "segamegacd"],
		"types": ["cue", "chd", "iso", "bin", "m3u"], "own": [],
		"run": ["ra:genesis_plus_gx", "ra:picodrive"], "covers": "Sega - Mega-CD - Sega CD"},
	"sega32x": {"name": "Mega Drive 32X", "short": "32X", "tint": "butter",
		"folders": ["32x", "sega32xjp", "sega32xna", "megadrive32x", "genesis32x"],
		"types": ["32x", "bin", "md", "smd", "zip", "7z"], "own": ["32x"],
		"run": ["ra:picodrive"], "covers": "Sega - 32X"},
	"gamegear": {"name": "Game Gear", "short": "Game Gear", "tint": "mint",
		"folders": ["gg", "segagamegear"],
		"types": ["gg", "bin", "zip", "7z"], "own": ["gg"],
		"run": ["ra:genesis_plus_gx", "ra:picodrive"], "covers": "Sega - Game Gear"},
	"saturn": {"name": "Saturn", "short": "Saturn", "tint": "butter",
		"folders": ["segasaturn", "saturnjp"],
		"types": ["cue", "chd", "m3u", "iso", "bin", "ccd", "mds", "toc"], "own": [],
		"run": ["ra:mednafen_saturn", "ra:yabasanshiro"], "covers": "Sega - Saturn"},
	"dreamcast": {"name": "Dreamcast", "short": "Dreamcast", "tint": "peach",
		"folders": ["dc", "segadreamcast"],
		"types": ["gdi", "cdi", "chd", "cue", "m3u", "iso"], "own": ["gdi", "cdi"],
		"run": ["ra:flycast"], "covers": "Sega - Dreamcast"},
	"neogeo": {"name": "Neo Geo", "short": "Neo Geo", "tint": "butter",
		"folders": ["neogeoaes", "neogeomvs", "aes", "mvs"],
		"types": ["zip", "7z", "neo"], "own": ["neo"], "arcade": true,
		"run": ["ra:fbneo", "ra:geolith"], "covers": "SNK - Neo Geo"},
	"arcade": {"name": "Arcade", "short": "Arcade", "tint": "peach",
		"folders": ["fbneo", "fba", "finalburnneo", "fbneoarcadegames", "cps", "cps1", "cps2", "cps3"],
		"types": ["zip", "7z"], "own": [], "arcade": true,
		"run": ["ra:fbneo", "ra:mame", "ra:mame2003_plus"], "covers": "FBNeo - Arcade Games"},
	"mame": {"name": "Arcade (MAME)", "short": "MAME", "tint": "sky",
		"folders": ["mamecurrent", "mameadvmame", "mame2003", "mame2010", "mamemame4all"],
		"types": ["zip", "7z"], "own": [], "arcade": true,
		"run": ["ra:mame", "ra:mame2003_plus", "ra:fbneo"], "covers": "MAME"},
}

## SteamGridDB's pages for the machines themselves. A search by name can end at
## a game that is called much the same.
const ART := {
	"nes": 5321195, "snes": 5321369, "n64": 5321187, "gb": 5330114, "gbc": 5331036, "gba": 5321240, "nds": 5327260, "n3ds": 5283557,
	"gc": 5327259, "wii": 5299128, "wiiu": 5283561, "switch": 5271314, "psx": 5327251, "ps2": 5327252, "ps3": 5327253, "psp": 5327257,
	"mastersystem": 5450226, "megadrive": 5353218, "segacd": 5461937, "sega32x": 5495151, "gamegear": 5432252, "saturn": 5414839,
	"dreamcast": 5327256, "neogeo": 5459988, "arcade": 5351300, "mame": 5250066,
}

## Types that several systems use: only a folder's name, a look inside or the
## player can tell which.
const SHARED: Array[String] = ["iso", "bin", "img", "chd", "cso", "zso", "ciso", "gcz", "rvz", "wia", "pbp", "cue", "ccd", "mds", "mdf", "m3u", "zip", "7z"]

static var _by_folder := _folders()
static var _by_type := _types()


## The system whose folder has this name, or "". "Nintendo - Game Boy",
## "Game Boy" and "gb" are all the same one.
static func by_folder(name: String) -> String:
	return _by_folder.get(plain(name), "")


## The only system with files of this type, or "".
static func by_type(ext: String) -> String:
	return _by_type.get(ext, "")


static func takes(system: String, ext: String) -> bool:
	return ext in ALL[system].types


static func is_arcade(system: String) -> bool:
	return ALL[system].get("arcade", false)


static func name_of(system: String) -> String:
	return ALL[system].name if ALL.has(system) else system


## Small letters and numbers only.
static func plain(name: String) -> String:
	var out := ""
	for c in name.to_lower():
		if (c >= "a" and c <= "z") or (c >= "0" and c <= "9"):
			out += c
	return out


static func _folders() -> Dictionary:
	var out := {}
	for id: String in ALL:
		var s: Dictionary = ALL[id]
		for name: String in [id, s.name, s.short, s.covers] + s.folders:
			if name != "" and not out.has(plain(name)):
				out[plain(name)] = id
	return out


static func _types() -> Dictionary:
	var out := {}
	for id: String in ALL:
		for ext: String in ALL[id].own:
			out[ext] = id
	return out
