class_name HomeSettings
extends SettingsGroup
## What the home screen does and shows. Arranging and sorting it is in Uchii's
## menu, where its tiles are in sight.

const COVERS := ["Uchii's own", "SteamGridDB"]


func _init(tools: SettingsTools) -> void:
	super(tools)
	id = "home"
	name = "Home screen"
	icon = "house-simple"
	about = "When it opens, and what it shows of your games."


func rows() -> Array[SettingRow]:
	var out: Array[SettingRow] = []
	if GameModeStart.is_possible():
		out.append(SettingRow.toggle("start", "power", "Open Uchii when Game Mode starts", GameModeStart.is_on(), func() -> void: GameModeStart.set_on(not GameModeStart.is_on()), "Steam starts as usual, and opens Uchii a few seconds later."))
	if Trailers.can_play():
		out.append(SettingRow.toggle("trailers", "film-strip", "Trailers on the home screen", Prefs.read("art/trailers"), func() -> void: Prefs.flip("art/trailers"), "A short, silent one plays when you stay on a Steam game. It uses more power."))
	if Accounts.has("steamgriddb"):
		out.append(SettingRow.choice("covers", "image", "Covers for store games", COVERS, int(Prefs.read("art/covers")), func(to: int) -> void:
			Prefs.write("art/covers", to == 1)
			_tools.use_covers.call()
		, "SteamGridDB has square covers made by players. Artwork you chose yourself stays."))
	else:
		out.append(SettingRow.page("covers", "image", "Covers for store games", COVERS[0], func() -> void: _tools.accounts.call("steamgriddb"), "SteamGridDB has more covers. That needs a key of your own, which you can add here."))
	return out
