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
const TRIES := 3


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
	_ask(pid, true)
	for i in TRIES:
		if EmulatorRun.ends_within(pid, seconds, Pcsx2State.is_written):
			return "closed" if i == 0 else "asked"
		if not _asks_back(pid):
			break
		print("PCSX2 still saves on a card")
		# That goes on once the question is gone.
		_say_no(pid)
		if not _wait(pid, dir, quiet):
			return "busy"
		_ask(pid, false)
	if _asks_back(pid):
		_say_no(pid)
		return "busy"
	EmulatorRun.stop(pid)
	return "stopped"


## TERM is what it takes best: closing the window saves nothing when the player
## has left full screen.
static func _ask(pid: int, is_first: bool) -> void:
	if WindowsEmulators.is_here():
		WindowsEmulators.close(pid)
	elif is_first or XWindows.close(EmulatorRun.inside(pid)) == 0:
		EmulatorRun.ask(pid)


## Its question is a window beside the game's.
static func _asks_back(pid: int) -> bool:
	return not WindowsEmulators.is_here() and XWindows.count(EmulatorRun.inside(pid)) > 1


static func _say_no(pid: int) -> void:
	for i in 3:
		XWindows.press([InGame.ESCAPE])
		OS.delay_msec(400)
		if not _asks_back(pid):
			return
