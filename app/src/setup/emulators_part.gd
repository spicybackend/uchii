class_name EmulatorsPart
extends SetupPart
## The emulators that the games here need and that are missing, in one list to
## install. Nothing is installed without the press of the button.

const TALL := 418.0
## Systems under "Ready to play", the last line for those that do not fit.
const MOST := 8


func _init(from: SetupDesk) -> void:
	super("emulators", from)


static func is_needed(d: SetupDesk) -> bool:
	return not EmulatorNeeds.missing(d.roms).is_empty() or not EmulatorNeeds.bios(d.roms).is_empty()


func title() -> String:
	var n := EmulatorNeeds.missing(desk.roms).size()
	return SetupWords.missing(n) if n > 0 else SetupWords.ALL_HERE


func sub() -> String:
	var all := EmulatorNeeds.missing(desk.roms)
	if all.is_empty():
		return SetupWords.ALL_HERE_SUB
	var ready := 0
	for one: Array in EmulatorNeeds.ready(desk.roms):
		ready += one[1]
	return SetupWords.missing_sub(ready, all.size(), all.reduce(func(sum: int, one: Dictionary) -> int: return sum + one.games, 0))


func buttons() -> Array:
	var n := desk.to_install().size()
	if n == 0:
		return super()
	return [{"id": "later", "text": SetupWords.NOT_NOW}, {"id": "install", "text": SetupWords.install(n, true), "icon": "download-simple", "main": true}]


func pressed_button(button: String) -> void:
	if button == "install":
		desk.install()
	done.emit()


func look() -> Array:
	desk.learn_used()
	return [title(), sub(), GamesPart._rows_look(_missing()), GamesPart._rows_look(_used()), EmulatorNeeds.ready(desk.roms), buttons()]


func draw() -> void:
	var used := _used()
	# One row of these at least, and two if there are more.
	var low := minf(SetupCard.tall(used), 180) if not used.is_empty() else 0.0
	var two := halves(0.61, TALL)
	var left := two[0]
	left.size.y -= low + 18 if low > 0 else 0.0
	card("missing", _missing(), left)
	if low > 0:
		card("used", used, Rect2(left.position.x, left.end.y + 18, left.size.x, low))
	_draw_ready(two[1])
	var n := desk.to_install().size()
	if n > 0 and not WindowsEmulators.is_here():
		on._words(on._page, SetupWords.WHILE if n > 1 else SetupWords.WHILE_ONE, 18, Vector2(SetupLayer.LEFT, on.size.y - SetupLayer.BUTTONS + 22), 420, Look.c.muted)


func draw_small(at: Rect2) -> void:
	var rows := _missing(false)
	var n := desk.to_install().size()
	if n > 0:
		rows.append(SettingRow.action("install", "download-simple", SetupWords.install(n, false), "", desk.install))
	rows.append_array(_used())
	if not EmulatorNeeds.ready(desk.roms).is_empty():
		rows.append(SettingRow.head(SetupWords.READY))
		rows.append_array(_ready_rows(4 if rows.size() < 3 else 2))
	if rows.is_empty():
		rows.append(SettingRow.fact("none", "disc", "No emulated games yet", ""))
	plain("missing", rows, at)


# ---- rows


func _missing(with_head := true) -> Array[SettingRow]:
	var out: Array[SettingRow] = []
	var all := EmulatorNeeds.missing(desk.roms)
	if with_head and not all.is_empty():
		out.append(SettingRow.head(SetupWords.BY_HAND if not FlatpakInstall.is_possible() else SetupWords.FROM_WINGET if WindowsEmulators.is_here() else SetupWords.FROM_FLATHUB))
	for one in all:
		out.append(_one(one))
	var needs := EmulatorNeeds.bios(desk.roms)
	for system in needs:
		var also := all.any(func(one: Dictionary) -> bool: return system in one.systems)
		var r := SettingRow.page("bios/" + system, "cpu", SetupWords.bios(system, also), "", desk.menus.add_folder.bind("bios"))
		r.below = SetupWords.BIOS_SUB
		r.sign = "bad"
		out.append(r)
	for system in EmulatorNeeds.own(desk.roms):
		var r := SettingRow.page("own/" + system, "wrench", SetupWords.OWN_NEEDED % RomSystems.name_of(system), "", desk.menus.emulators.add_own.bind(system))
		r.below = SetupWords.OWN_NEEDED_SUB % GameSettings.count(desk.roms.of(system).size())
		out.append(r)
	if with_head and out.is_empty():
		var none := SettingRow.fact("none", "check", SetupWords.ALL_HERE_SUB, "")
		none.sign = "good"
		out.append(none)
	return out


func _one(one: Dictionary) -> SettingRow:
	var r: SettingRow
	match desk.install_state(one.id):
		"now": r = SettingRow.fact(one.id, "download-simple", one.name, "Installing, %d%%" % int(desk.installer.progress * 100))
		"waits": r = SettingRow.fact(one.id, "clock", one.name, "Comes next")
		"here": r = SettingRow.fact(one.id, "check-circle", one.name, "Installed")
		var how:
			if desk.can_install(one):
				r = SettingRow.tick(one.id, "disc", one.name, not desk.unticked.has(one.id), _tick.bind(one.id))
				# Asking for it goes online, so only while the player is here.
				r.value = desk.installer.size_text(one.package) if is_open else ""
				if how == "failed":
					r.value = "Did not work"
			else:
				r = SettingRow.page(one.id, "disc", one.name, "", desk.menus.emulators.emulator.bind(one.id))
	r.below = SetupWords.for_systems(one.systems, one.games)
	if desk.install_state(one.id) == "failed":
		r.below = str(desk.queue.failed[one.id])
	return r


func _tick(id_: String) -> void:
	if not desk.unticked.erase(id_):
		desk.unticked[id_] = true


func _used() -> Array[SettingRow]:
	var out: Array[SettingRow] = []
	for emulator in desk.used:
		var ours := Emulators.uses_ours(emulator)
		var name_ := Emulators.name_of(emulator)
		var r := SettingRow.choice("used/" + emulator, "sliders-horizontal", SetupWords.USED_OURS % name_ if ours else name_ + " keeps your settings", [EmulatorMenus.WORD_FOR[false], EmulatorMenus.WORD_FOR[true]], int(ours), func(to: int) -> void: Emulators.use_ours(emulator, to == 1))
		r.below = SetupWords.USED_OURS_SUB if ours else SetupWords.USED_SUB
		out.append(r)
	return out


func _ready_rows(most: int) -> Array[SettingRow]:
	var out: Array[SettingRow] = []
	var all := EmulatorNeeds.ready(desk.roms)
	var shown := all.size() if all.size() <= most else most - 1
	for one: Array in all.slice(0, shown):
		var r := SettingRow.fact("ready/" + str(one[0]), "check", RomSystems.name_of(one[0]), str(one[1]))
		r.sign = "good"
		out.append(r)
	if all.size() > shown:
		out.append(SettingRow.fact("ready", "stack", "%d more systems" % (all.size() - shown), str(all.slice(shown).reduce(func(sum: int, one: Array) -> int: return sum + one[1], 0))))
	return out


## Only to read, so the rows stand closer.
func _draw_ready(at: Rect2) -> void:
	var back := Panel.new()
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_theme_stylebox_override("panel", Look.box(Look.c.panel, 34, 24))
	on._put(back, at.position, at.size)
	var list := VBoxContainer.new()
	list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list.add_theme_constant_override("separation", 0)
	list.position = Vector2(32, 16)
	list.size = at.size - Vector2(64, 32)
	back.add_child(list)
	var head := Look.label(SetupWords.READY, 16, 800, Look.c.muted)
	head.custom_minimum_size.y = 34
	list.add_child(head)
	var rows := _ready_rows(MOST)
	if rows.is_empty():
		list.add_child(Look.label("Nothing yet", 18, 800, Look.c.muted))
	for r in rows:
		var line := HBoxContainer.new()
		line.custom_minimum_size.y = 43
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_theme_constant_override("separation", 12)
		line.add_child(StatusPill.badge("good", 24) if r.sign != "" else Look.icon(r.icon, 24, Look.c.muted))
		var name_ := Look.label(r.text, 18)
		name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_.clip_text = true
		name_.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		line.add_child(name_)
		line.add_child(Look.label(r.value, 18, 700, Look.c.muted))
		list.add_child(line)
