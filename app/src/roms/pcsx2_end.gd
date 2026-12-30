class_name Pcsx2End
## Closes PCSX2 so that it saves its state and no memory card is cut short.
##
## It will not close within 300 pictures of the last write to a card. Asked too
## early, it stops the game in the middle of that and shows a question, which a
## controller cannot answer. So Uchii waits until the card is quiet, and says
## "No" for the player if the question comes after all.
##
## It has to be asked once only: a second TERM ends it on the spot, and closing
## its window twice makes it crash, both without a state.

## Seconds: 300 pictures at 50 a second, and one as files only know whole ones.
const QUIET := 7.2
## Nobody saves for as long as this.
const LONGEST := 60.0
const TRIES := 4


## The seconds since a card was written, or many.
static func rested(dir: String) -> float:
	var last := 0
	var all := Array(DirAccess.get_files_at(dir)).map(func(f: String) -> String: return dir + "/" + f) if DirAccess.dir_exists_absolute(dir) else []
	for d in DirAccess.get_directories_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray():
		for inner in DirAccess.get_directories_at(dir + "/" + d):
			all.append_array(Array(DirAccess.get_files_at(dir + "/" + d + "/" + inner)).map(func(f: String) -> String: return dir + "/" + d + "/" + inner + "/" + f))
	for f: String in all:
		last = maxi(last, FileAccess.get_modified_time(f))
	var ago := Time.get_unix_time_from_system() - last
	# A time in the future says nothing.
	return ago if ago >= 0.0 else INF


## True once the cards are quiet, or when the emulator has ended meanwhile.
static func _wait(pid: int, dir: String, quiet: float) -> bool:
	var until := Time.get_ticks_msec() + int(LONGEST * 1000)
	while OS.is_process_running(pid) and rested(dir) < quiet:
		if Time.get_ticks_msec() > until:
			return false
		OS.delay_msec(100)
	return true


## The same words as EmulatorRun.end, and "busy" when it still saves on a card
## and goes on running. For a worker.
static func end(pid: int, dir := Pcsx2State.cards(), seconds := 6.0, quiet := QUIET) -> String:
	if not _wait(pid, dir, quiet):
		return "busy"
	if not OS.is_process_running(pid):
		return "closed"
	var had := _windows(pid)
	for i in TRIES:
		_ask(pid, i == 0)
		if _ends(pid, seconds, had):
			return "closed" if i == 0 else "asked"
		if _windows(pid) <= had:
			# It hangs. But never cut a card short, whatever else is wrong.
			if rested(dir) < quiet:
				return "busy"
			EmulatorRun.stop(pid)
			return "stopped"
		print("PCSX2 still saves on a card")
		_say_no(pid, had)
		# It counts pictures, not time, and a slow game makes few of them. They
		# go on only now that the question is gone.
		if EmulatorRun.ends_within(pid, quiet, Callable()):
			return "asked"
		if not _wait(pid, dir, quiet):
			return "busy"
	return "busy"


## False when it asks something, or does nothing for so many seconds.
static func _ends(pid: int, seconds: float, had: int) -> bool:
	var start := Time.get_ticks_msec()
	var asks := 0
	while Time.get_ticks_msec() - start < seconds * 1000:
		if EmulatorRun.ends_within(pid, 0.3, Callable()):
			return true
		asks = asks + 1 if _windows(pid) > had else 0
		# Seen twice, as windows come and go while it closes.
		if asks > 1:
			return false
	return EmulatorRun.ends_within(pid, 0.0, Pcsx2State.is_written)


## TERM is what it takes best: closing the window saves nothing when the player
## has left full screen.
static func _ask(pid: int, is_first: bool) -> void:
	if WindowsEmulators.is_here():
		WindowsEmulators.close(pid)
	elif is_first or XWindows.close(EmulatorRun.inside(pid)) == 0:
		EmulatorRun.ask(pid)


## Its question is one more window beside the game's.
static func _windows(pid: int) -> int:
	if WindowsEmulators.is_here():
		return WindowsHelper.run(["windows", str(pid)]).to_int()
	return XWindows.count(EmulatorRun.inside(pid))


static func _say_no(pid: int, had: int) -> void:
	for i in 3:
		if WindowsEmulators.is_here():
			WindowsHelper.run(["no", str(pid)])
		else:
			XWindows.press([InGame.ESCAPE])
		OS.delay_msec(400)
		if _windows(pid) <= had:
			return
