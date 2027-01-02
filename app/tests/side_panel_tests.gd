extends RefCounted
## The panel at the side: it takes the whole height, its foot stays, its rows
## scroll. And the one over a game that waits until it is called.

var t: Object


## Nothing of this computer is asked.
class Still:
	extends SystemControl
	func read() -> void:
		pass


func _init(tests: Object) -> void:
	t = tests


func run() -> void:
	await panel()
	waiting()


func _about(rows: Array) -> Dictionary:
	return {"rows": rows, "fast": false, "menu": "RetroArch", "slot": 0, "slots": [0, 9], "saved": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "closing": "yes", "hint": "Hold Legion R: RT fast forward"}


func panel() -> void:
	var system := Still.new()
	system.volume = 0.5
	system.brightness = 0.5
	for steam: bool in [false, true]:
		var p := QuickPanel.new(system, [80, false], steam, true, null, _about(["slot", "save", "load", "undo", "fast", "restart", "menu"] if steam else ["menu"]))
		t.root.add_child(p)
		p.set_anchors_preset(Control.PRESET_TOP_LEFT)
		p.size = Vector2(1280, 800)
		for i in 3:
			await t.process_frame
		t.eq(p.card.get_global_rect(), Rect2(1280 - SidePanel.SIDE, 0, SidePanel.SIDE, 800), "it takes the whole side")
		t.eq(p._rows.all(func(r: Control) -> bool: return r.size.y >= QuickPanel.LEAST and r.size.y <= QuickPanel.TALLEST), true, "no row is too low for a finger")
		t.eq(p._hints_row.get_child_count(), 2, "what the buttons do is at its foot")
		var foot := p._hints_row.get_global_rect()
		t.eq(foot.end.y, 800.0, "which is at the bottom")
		var list := p._scroll.get_global_rect()
		t.eq(list.end.y <= foot.position.y, true, "and the rows end above it")
		var more: SidePanel.MoreHere = p._scroll.get_parent().get_child(1)
		t.eq(more.there(), [false, steam] as Array[bool], "only a long list goes on below")
		var seen := true
		for i in p._ids.size():
			seen = seen and list.grow(1).encloses(p._rows[p._at].get_global_rect())
			p.move(Vector2i.DOWN)
			await t.process_frame
			await t.process_frame
		t.eq(seen and list.grow(1).encloses(p._rows[-1].get_global_rect()), true, "the ring is always in sight")
		t.eq(more.there(), [steam, false] as Array[bool], "the last row is the end")
		var at := p._scroll.scroll_vertical
		p.refresh()
		await t.process_frame
		await t.process_frame
		t.eq(p._scroll.scroll_vertical, at, "a new value leaves the list where it was")
		p.slide_in()
		t.eq([p._holder.offset_left, p._shade.modulate.a], [SidePanel.SIDE, 0.0], "it comes from beyond the edge")
		system.changed.emit()
		t.eq(p._holder.offset_left > 0.0, true, "and a value that arrives does not make it jump")
		await t.create_timer(SidePanel.SLIDE + 0.15).timeout
		t.eq([p._holder.offset_left, p._shade.modulate.a], [0.0, 1.0], "until it is all there")
		p.free()
	system.free()


func waiting() -> void:
	var now := ButtonMap.panel_command(false, false)
	var later := ButtonMap.panel_command(false, false, "uchii-panel-ready-7")
	t.eq([PanelWindow.waits_for(now), PanelWindow.waits_for(later)], [0, OS.get_process_id()], "one that waits knows for which Uchii")
	t.eq([now.has("--unit=" + ButtonMap.UNIT), later.has("--unit=uchii-panel-ready-7"), later.has(PanelWindow.OVER_GAME)], [true, true, true], "under a name of its own")
	var b := ButtonMap.new()
	b._want = "game"
	b._keep_ready(1.0)
	t.eq([b._ready_in.is_stopped(), b._call_ready()], [true, {}], "on a desktop none waits, where everybody would see its window")
	b.free()
