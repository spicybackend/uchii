class_name XboxLibrary
## Finds the games of the Xbox app and Game Pass on Windows, and only reads.
## They are packages like all apps of Microsoft's store, so nothing about one
## tells that it is a game. But Gaming Services, which installs them for the
## Xbox app, keeps a list of its own with just the games.

const LIST := "HKLM\\SOFTWARE\\Microsoft\\GamingServices\\PackageRepository\\Package"
## What this Windows user has, with the folder of each.
const MINE := "HKCU\\Software\\Classes\\Local Settings\\Software\\Microsoft\\Windows\\CurrentVersion\\AppModel\\Repository\\Packages\\"


## `{ found, games }`: whether the Xbox app can install games here at all.
static func scan() -> Dictionary:
	var games: Array[Game] = []
	if OS.get_name() != "Windows" or OS.get_environment("UCHII_XBOX") == "off":
		return {"found": false, "games": games}
	var out := []
	var found := OS.execute("reg", ["query", LIST], out) == 0
	for package in packages("".join(out)):
		out = []
		# Another person's game on this computer is on the list too.
		if OS.execute("reg", ["query", MINE + package, "/v", "PackageRootFolder"], out) == 0:
			var g := read(package, value("".join(out), "PackageRootFolder").replace("\\", "/"))
			if g:
				games.append(g)
	return {"found": found, "games": games}


## The list as it is, to see whether it changed.
static func mark() -> String:
	var out := []
	if OS.get_name() == "Windows":
		OS.execute("reg", ["query", LIST], out)
	return "".join(out)


## The names of the packages in what `reg` says.
static func packages(said: String) -> Array[String]:
	var out: Array[String] = []
	for line in said.split("\n"):
		var name_ := line.get_slice("REG_SZ", 0).strip_edges()
		if line.contains("REG_SZ") and family(name_) != "":
			out.append(name_)
	return out


static func value(said: String, name_: String) -> String:
	for line in said.split("\n"):
		if line.strip_edges().begins_with(name_ + " ") and line.contains("REG_SZ"):
			return line.get_slice("REG_SZ", 1).strip_edges()
	return ""


## `Maker.Game_1.2.3.0_x64__abc` without what changes with an update:
## `Maker.Game_abc`. "" for anything else.
static func family(package: String) -> String:
	var p := package.split("_")
	var out := p[0] + "_" + p[-1]
	return out if p.size() == 5 and p[0] != "" and p[-1] != "" and Game.safe_id(out) else ""


## Null for what cannot be started, such as an add-on.
static func read(package: String, folder: String) -> Game:
	var about := StoreFiles.whole(folder + "/AppxManifest.xml")
	var app := _first(about, "<Application\\s[^>]*?\\bId=\"([^\"]+)\"")
	if not Game.safe_id(app):
		return null
	var g := Game.new()
	g.store = "xbox"
	g.id = family(package)
	g.xbox_app = app
	g.folder = folder
	# Some only say where in the package their name is.
	for name_: String in [_first(about, "<DisplayName>([^<]+)</DisplayName>"), _first(StoreFiles.whole(folder + "/MicrosoftGame.config"), "\\bDefaultDisplayName=\"([^\"]+)\""), package.get_slice("_", 0).get_slice(".", 1)]:
		if g.title == "" and not name_.begins_with("ms-resource:"):
			g.title = name_.xml_unescape().strip_edges()
	XboxArt.dress(g)
	return g


static func _first(text: String, pattern: String) -> String:
	var m := RegEx.create_from_string(pattern).search(text)
	return m.get_string(1) if m else ""
