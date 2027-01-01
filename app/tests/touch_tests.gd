extends "res://tests/by_hand.gd"
## Dragging the pages that are longer than the screen, with a finger as Game Mode
## sends it, a mouse, and with a real one.

var _pointer: Pointer
var did := []


func run() -> void:
	t.root.size = Vector2i(1280, 800)
	_pointer = Pointer.new()
	t.root.add_child(_pointer)
	await menu()
	await activity()
	await others()
	_pointer.free()
	Mouse.stop()


func _show(page: Layer) -> void:
	t.root.add_child(page)
	for i in 3:
		await t.process_frame


## Down at `from` and up at `from` + `by`, in steps, and back first if `back`.
func drag(from: Vector2, by: float, back := false) -> void:
	await wait(0.35)
	move(from)
	press(true)
	await t.process_frame
	for i in 10:
		move(from + Vector2(0, by * (i + 1) / 10.0), true)
		await t.process_frame
	if back:
		move(from, true)
		await t.process_frame
	press(false)
	await t.process_frame


## The same with a real finger: Godot tells it twice, as that and as a mouse.
func real_drag(from: Vector2, by: float, only_mouse := false) -> void:
	for step in 12:
		var to := from + Vector2(0, by * clampi(step, 0, 10) / 10.0)
		var is_touch := step in [0, 11]
		var e: InputEvent = InputEventScreenTouch.new() if is_touch else InputEventScreenDrag.new()
		e.position = to
		if is_touch:
			e.pressed = step == 0
		else:
			e.relative = Vector2(0, by / 10.0)
		var m: InputEventMouse = InputEventMouseButton.new() if is_touch else InputEventMouseMotion.new()
		m.device = InputEvent.DEVICE_ID_EMULATION
		m.position = to
		m.global_position = to
		m.button_mask = MOUSE_BUTTON_MASK_LEFT if step < 11 else 0
		if is_touch:
			m.button_index = MOUSE_BUTTON_LEFT
			m.pressed = step == 0
		else:
			m.relative = Vector2(0, by / 10.0)
		t.root.push_input(m)
		if not only_mouse:
			t.root.push_input(e)
		await t.process_frame


func menu() -> void:
	var m := UchiiMenu.new("Systems", func() -> Array: return range(20).map(func(i: int) -> Array: return [str(i), "gear-six", "System %d" % i, ""]))
	m.picked.connect(func(id: String) -> void: did.append(id))
	await _show(m)
	var s := m._scroll
	var middle := s.get_global_rect().get_center()
	await drag(middle, -200)
	t.eq([s.scroll_vertical, did], [200, []], "a finger in Game Mode drags a long menu, and chooses nothing")
	await drag(middle, 120, true)
	t.eq([absf(s.scroll_vertical - 200) < DragList.STAYS, did], [true, []], "nor when it comes back to where it began")
	await drag(middle, 5000)
	t.eq(s.scroll_vertical, 0, "to the top and no further")
	await real_drag(middle, -200, true)
	t.eq(s.scroll_vertical, 0, "what Godot makes of a real finger is left to Godot")
	await real_drag(middle, -200)
	# Godot leaves out the first few pixels, and rolls on afterwards.
	var by := s.scroll_vertical
	t.eq([by > 120 and by < 260, did], [true, []], "a real finger scrolls it once, not twice")
	for i in 90:
		await t.process_frame
	s.scroll_vertical = 0
	await t.process_frame
	await tap(m._rows[3].get_global_rect().get_center())
	t.eq(did, ["3"], "a tap chooses its row")
	m.free()


func activity() -> void:
	var a := Activity.new()
	for i in 20:
		a.add("x/%d" % i, Activity.past("good", "Something %d" % i, "It went well"))
	var p := ActivityPanel.new(a)
	await _show(p)
	await drag(p._scroll.get_global_rect().get_center(), -200)
	t.eq([p._scroll.scroll_vertical, p._at], [200, 0], "Activity too")
	p.free()
	a.free()


## Each of these has rows that must let the finger through to the list.
func others() -> void:
	var g := Game.new()
	g.store = "steam"
	g.id = "1"
	g.title = "Made up"
	g.achievements = 30
	var art := Art.new()
	var facts := {"list": range(30).map(func(i: int) -> Dictionary: return {"name": "No %d" % i, "about": "x", "icon": "", "got": 0, "share": 5.0})}
	var dir := OS.get_user_data_dir() + "/test-touch"
	for i in 30:
		DirAccess.make_dir_recursive_absolute("%s/folder %02d" % [dir, i])
	var picker := FolderPicker.new("Where?")
	picker._path = dir
	picker._back.assign([0])
	picker.refresh()
	picker.picked.connect(func(path: String) -> void: did.append(path))
	var reports := Reports.new()
	var report := ReportLayer.new("problem", reports)
	report._text = "line\n".repeat(200)
	var web: Web = load("res://tests/hover_tests.gd").Deaf.new()
	var sgdb := SteamGrid.new()
	sgdb.web = web
	art.web = web
	Accounts.write("steamgriddb", {"key": "made-up"})
	var artwork := ArtworkLayer.new(g, sgdb, art)
	artwork._found.square = range(40).map(func(i: int) -> Dictionary: return {"thumb": "", "url": "", "by": "Someone"})
	did.clear()
	for page: Layer in [AchievementsLayer.new(g, facts, art), picker, report, artwork]:
		await _show(page)
		var s: TouchScroll = page._scroll
		# Not between two pictures.
		await drag(s.get_global_rect().get_center() + Vector2(60, 0), -200)
		t.eq([s.scroll_vertical, did, page.get("_at") in [0, null]], [200, [], true], "and " + page.get_script().get_global_name())
		page.free()
	Accounts.forget("steamgriddb")
	for one: Node in [art, reports, sgdb, web]:
		one.free()
	t.wipe(dir)
