class_name GamesPart
extends SetupPart
## Where games come from: the stores, the folders with ROMs, the RomM server.

const TALL := 330.0
const STRIP := 522.0


func _init(from: SetupDesk) -> void:
	super("games", from)


func title() -> String:
	return SetupWords.games_title(desk.count(), desk.is_looking.call())


func sub() -> String:
	return SetupWords.NOTHING_SUB if desk.is_empty() else SetupWords.GAMES_SUB


func buttons() -> Array:
	return [{"id": "next", "text": SetupWords.WITHOUT}] if desk.is_empty() else super()


func start() -> Array:
	return ["roms", "add"] if desk.is_empty() else super()


func look() -> Array:
	desk.learn_folders()
	var out := [desk.is_empty(), title(), _rows_look(_stores()), _rows_look(_roms())]
	if desk.is_empty():
		return out + [_looked_in()]
	return out + [CoverStrip.look(desk.tiles.call())]


static func _rows_look(rows: Array[SettingRow]) -> Array:
	return rows.map(func(r: SettingRow) -> Array: return r.look())


func draw() -> void:
	if desk.is_empty():
		_draw_nothing()
		return
	# With more folders than fit, they get the room of the covers.
	var need := maxf(SetupCard.tall(_stores()), SetupCard.tall(_roms()))
	var fits := need <= TALL
	var two := halves(0.5, TALL if fits else SetupLayer.BUTTONS * -1 + on.size.y - SetupLayer.TOP - 16)
	card("stores", _stores(), two[0])
	card("roms", _roms(), two[1])
	if fits:
		on._put(CoverStrip.new(desk.tiles.call(), desk.art, on._wide()), Vector2(SetupLayer.LEFT, STRIP))


func draw_small(at: Rect2) -> void:
	var rows := _found_stores()
	rows.append_array(_folder_rows())
	rows.append_array(_ways())
	var was: int = Prefs.read(SetupStart.GAMES)
	if was >= 0 and desk.count() > was:
		rows.append(SettingRow.fact("new", "sparkle", "%d new since the last setup" % (desk.count() - was), ""))
	plain("roms", rows, at)


# ---- rows


func _stores() -> Array[SettingRow]:
	var out: Array[SettingRow] = [SettingRow.head(SetupWords.STORES)]
	var found: Dictionary = desk.tools.sources.call()
	for source: String in GameLibrary.SOURCES:
		if found.has(source):
			out.append(_store(source, found[source]))
		elif source != "xbox" or OS.get_name() == "Windows":
			out.append(SettingRow.fact(source, GameSettings.ICONS[source], GameLibrary.SOURCES[source], "Looking" if desk.is_looking.call() and found.is_empty() else "Not found"))
	return out


func _found_stores() -> Array[SettingRow]:
	var out: Array[SettingRow] = []
	var found: Dictionary = desk.tools.sources.call()
	for source: String in GameLibrary.SOURCES:
		if found.has(source):
			out.append(_store(source, found[source]))
	return out


func _store(source: String, n: int) -> SettingRow:
	var is_on := not GameLibrary.is_hidden(source)
	var r := SettingRow.toggle(source, GameSettings.ICONS[source], GameLibrary.SOURCES[source], is_on, func() -> void:
		GameLibrary.hide(source, is_on)
		desk.tools.sources_changed.call())
	r.value = GameSettings.count(n)
	return r


func _roms() -> Array[SettingRow]:
	var out: Array[SettingRow] = [SettingRow.head(SetupWords.ROMS)]
	out.append_array(_folder_rows())
	if out.size() == 1:
		out.append(SettingRow.fact("none", "folder", "Looking for folders" if not desk.roms.ready_once else "No ROM folder found", ""))
	out.append_array(_ways())
	return out


func _folder_rows() -> Array[SettingRow]:
	var out: Array[SettingRow] = []
	for path: String in desk.folders:
		var is_on: bool = desk.folders[path]
		var what := desk.in_folder(path)
		var waits := desk.roms.unclear.keys().any(func(f: String) -> bool: return f.begins_with(path))
		var text := SetupWords.LEFT_OUT if not is_on else SetupWords.WAITS if what[0] == 0 and waits else SetupWords.rom_folder(what[0], what[1])
		var r := SettingRow.toggle(path, "folder", text, is_on, desk.use_folder.bind(path, not is_on))
		r.below = RomPlaces.short(path, 40)
		out.append(r)
	var n := desk.roms.unclear.size()
	if n > 0:
		var first: String = desk.roms.unclear.keys()[0]
		var ask := SettingRow.page("ask", "question", "Which system is “%s”?" % first.get_file() if n == 1 else "Which systems are these?", "", desk.menus.unclear)
		ask.needs = n
		out.append(ask)
	return out


func _ways() -> Array[SettingRow]:
	var is_there := Accounts.has("romm")
	return [
		SettingRow.page("add", "folder-plus", SetupWords.ADD_FOLDER, "", desk.menus.add_folder.bind("roms")),
		SettingRow.page("romm", "cloud", SetupWords.ROMM, GameSettings.count(desk.romm.count()) if is_there and desk.romm.count() > 0 else "Connected" if is_there else "Connect", func() -> void: desk.tools.accounts.call("romm")),
	]


# ---- when there is nothing


func _draw_nothing() -> void:
	var two := halves(0.61, 396)
	card("roms", _what_to_do(), two[0])
	var rows: Array[SettingRow] = [SettingRow.head(SetupWords.LOOKED)]
	var all := _looked_in()
	# What does not fit is counted, as this card is only to read.
	var most := 5 if all.size() <= 5 else 4
	for one: Array in all.slice(0, most):
		rows.append(SettingRow.fact(one[0], one[1], one[0], one[2]))
	if all.size() > most:
		rows.append(SettingRow.fact("more", "hard-drives", "%d more drives" % (all.size() - most), "No ROM folder"))
	var c := SetupCard.new("looked", rows, two[1])
	on._page.add_child(c)
	c.list.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _what_to_do() -> Array[SettingRow]:
	var out: Array[SettingRow] = []
	var found: Dictionary = desk.tools.sources.call()
	if found.is_empty():
		out.append(_two(SettingRow.fact("store", "storefront", SetupWords.NO_STORE, ""), SetupWords.NO_STORE_SUB))
	else:
		var names := found.keys().map(func(s: String) -> String: return GameLibrary.SOURCES[s])
		out.append(_two(SettingRow.fact("store", GameSettings.ICONS[found.keys()[0]], "%s %s here, without games" % [SetupWords.listed(names), "is" if names.size() == 1 else "are"], ""), SetupWords.STORE_EMPTY_SUB))
	out.append(_two(SettingRow.page("add", "folder-plus", SetupWords.ADD_FOLDER_LONG, "", desk.menus.add_folder.bind("roms")), SetupWords.ADD_FOLDER_SUB))
	if Accounts.has("romm"):
		out.append(_two(SettingRow.page("romm", "cloud", SetupWords.ROMM, "Connected", func() -> void: desk.tools.accounts.call("romm")), SetupWords.ROMM_SUB))
	else:
		out.append(_two(SettingRow.page("romm", "cloud", SetupWords.ROMM_LONG, "", func() -> void: desk.tools.accounts.call("romm")), SetupWords.ROMM_SUB))
	out.append(_two(SettingRow.action("again", "arrows-clockwise", SetupWords.AGAIN, "", func() -> void: desk.tools.look_for_games.call()), SetupWords.AGAIN_SUB))
	return out


static func _two(r: SettingRow, below: String) -> SettingRow:
	r.below = below
	return r


## `[name, icon, what was there]`.
func _looked_in() -> Array:
	var out := []
	var found: Dictionary = desk.tools.sources.call()
	for source: String in GameLibrary.SOURCES:
		if source != "xbox" or OS.get_name() == "Windows":
			out.append([GameLibrary.SOURCES[source], GameSettings.ICONS[source], "No games" if found.has(source) else "Not found"])
	for place in _drives():
		var has: bool = desk.folders.keys().any(func(f: String) -> bool: return f.begins_with(place.trim_suffix("/") + "/"))
		var words := RomPlaces.short(place, 200)
		out.append([words if words.length() <= 22 else place.get_file(), "house-simple" if place == RomPlaces.home() else "hard-drives", "No games in it" if has else "No ROM folder"])
	return out


var _places: Array[String] = []


## Asked once for each time this step opens: a slow card takes a moment.
func _drives() -> Array[String]:
	if _places.is_empty():
		_places = FolderPicker.places()
	return _places
