class_name Problems
## Notices what goes wrong in Uchii itself, and words it for a report without
## names of games, files or people. Nothing here sends anything, see Reports.

## When the start before this one was.
const NOTE := "user://running.json"
const LOG := "user://logs/godot.log"
const MOST := 10
const LINES := 60

## `{ what, frames }` of this session, each place once. A frame is
## `[file, line, function]`, the innermost first.
static var all: Array[Dictionary] = []
## What the log of the last session says: "crash", "error" or "".
static var before := ""
static var log_before := ""
## Unix time from which the logs count: the start before this one, or an older
## one while the player was not asked about it yet.
static var _from := 0.0
## Told on the main thread of each new one.
static var heard := Callable()
static var _lock := Mutex.new()
static var _ear: Ear


## Hears errors as the log gets them, on whatever thread they happen. It must
## not cause one itself.
class Ear extends Logger:
	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor: bool, type: int, traces: Array[ScriptBacktrace]) -> void:
		if type != ERROR_TYPE_SCRIPT:
			return
		var frames := []
		for t in traces:
			for i in t.get_frame_count():
				frames.append([t.get_frame_file(i), t.get_frame_line(i), t.get_frame_function(i)])
		Problems.note(rationale if rationale != "" else code, frames if not frames.is_empty() else [[file, line, function]])


static func listen() -> void:
	if _ear == null:
		_ear = Ear.new()
		OS.add_logger(_ear)


static func note(what: String, frames: Array) -> void:
	_lock.lock()
	var is_new := all.size() < MOST and not all.any(func(p: Dictionary) -> bool: return p.frames[0] == frames[0])
	var p := {"what": clean(what), "frames": frames}
	if is_new:
		all.append(p)
	_lock.unlock()
	if is_new and heard.is_valid():
		heard.call_deferred(p)


## Looks how the last session went, and notes that this one began.
static func begin() -> void:
	var was: Variant = JSON.parse_string(FileAccess.get_file_as_string(NOTE)) if FileAccess.file_exists(NOTE) else null
	_from = 0.0
	if was is Dictionary and was.get("at") is float:
		_from = was.ask if was.get("ask") is float else was.at
		var dir := LOG.get_base_dir()
		for f in DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray():
			# Godot keeps a few, named by date.
			if not f.begins_with("godot") or f == LOG.get_file() or FileAccess.get_modified_time(dir + "/" + f) < _from:
				continue
			var text := FileAccess.get_file_as_string(dir + "/" + f)
			var how := outcome(text)
			if how != "" and before != "crash":
				before = how
				log_before = text
	_note_start(before != "" and _from > 0.0)


## The player was asked about it, or chose before what happens with it.
static func settled() -> void:
	_note_start(false)


static func _note_start(asks: bool) -> void:
	var out := {"at": int(Time.get_unix_time_from_system())}
	if asks:
		out.ask = int(_from)
	var f := FileAccess.open(NOTE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(out))


## Steam ends Uchii without a word too, and so does an empty battery. Only a
## crash leaves these words.
static func outcome(log_: String) -> String:
	return "crash" if log_.contains(": Program crashed") else "error" if log_.contains("SCRIPT ERROR: ") else ""


# ---- words for a report


## Without anything that says whose computer it is or what is played on it.
static func clean(text: String) -> String:
	for service: String in Accounts.SERVICES:
		for f: Array in Accounts.SERVICES[service].fields:
			if Accounts.read(service, f[0]).length() > 2:
				text = text.replace(Accounts.read(service, f[0]), "<%s>" % f[0])
	var r := RegEx.new()
	# RomM's keys, also one that Uchii has not kept yet.
	r.compile("\\brmm_\\w+")
	text = r.sub(text, "<token>", true)
	# Links that start a game have its ids in them.
	r.compile("(?i)\\b(?:https?|heroic|com\\.epicgames\\.launcher)://[^\\s\"']+")
	text = r.sub(text, "<address>", true)
	# A name of a file can hold spaces, so it goes up to the quote or the end
	# of the line. Our own scripts are no secret.
	r.compile("(?m)(?<![\\w:/.<])(?:user://|file://|[A-Za-z]:[\\\\/]|~/|/(?=[^\\s/]+/))[^\"'\\n]*")
	text = r.sub(text, "<file>", true)
	# The player's own server can be called anything, "romm" too, which is also
	# a folder of ours.
	var server := RommAddress.host(Accounts.read("romm", "address"))
	for name_: String in [server, server.get_slice(":", 0)]:
		if name_.length() > 2:
			r.compile("(?i)(?<![\\w/.-])\\Q%s\\E(?![\\w/-]|\\.\\w)" % name_)
			text = r.sub(text, "<server>", true)
	r.compile("\\b(steam|epic|romm?):[\\w-]+(?:\\.[\\w-]+)*")
	text = r.sub(text, "$1:<game>", true)
	# Most of Epic's ids look like this, and can be looked up. RomM's secrets
	# are longer.
	r.compile("(?i)\\b[0-9a-f]{32,}\\b")
	text = r.sub(text, "<id>", true)
	for name_: String in [OS.get_environment("USER"), OS.get_environment("USERNAME")]:
		if name_.length() > 2:
			text = text.replace(name_, "<user>")
	return text


## What helps to find it again: the version, the device, what it runs on.
static func facts() -> Dictionary:
	var pads := Input.get_connected_joypads().map(func(d: int) -> String: return Input.get_joy_name(d))
	var out := {
		"Uchii": str(ProjectSettings.get_setting("application/config/version")),
		"Device": _model(),
		"System": ("%s %s" % [OS.get_distribution_name(), OS.get_version()]).strip_edges(),
		"Mode": "Game Mode" if ButtonMap.can_cover_games() else "Desktop",
		"Graphics": RenderingServer.get_video_adapter_name(),
		"Controllers": ", ".join(pads) if not pads.is_empty() else "None",
	}
	for k: String in out:
		out[k] = clean(out[k])
	return out


static func _model() -> String:
	var words := PackedStringArray()
	for f: String in ["product_name", "product_version"]:
		var path := "/sys/devices/virtual/dmi/id/" + f
		if FileAccess.file_exists(path):
			words.append(FileAccess.open(path, FileAccess.READ).get_line().strip_edges())
	return " ".join(words).strip_edges() if not words.is_empty() else "Unknown"


## The whole report, as the player sees it. `kind` is what it is about.
static func report(kind: String) -> String:
	var out := PackedStringArray(["About: " + kind])
	var f := facts()
	for k: String in f:
		out.append("%s: %s" % [k, f[k]])
	_lock.lock()
	for p in all:
		out.append("\n%s\n  %s" % [p.what, "\n  ".join(p.frames.map(func(one: Array) -> String: return "%s:%d %s" % one))])
	_lock.unlock()
	if before != "":
		out.append("\nLog of the session before:\n" + "\n".join(last_lines(log_before)))
	out.append("\nLog:\n" + "\n".join(last_lines(FileAccess.get_file_as_string(LOG))))
	return "\n".join(out)


## The end of a log, without the list of video codecs at its start.
static func last_lines(text: String) -> PackedStringArray:
	var lines := PackedStringArray()
	for line in clean(text).split("\n"):
		if line.strip_edges() != "" and not line.begins_with("\tdecode") and not line.contains("  codec: ") and not line.begins_with("Supported video") and not line.begins_with("===="):
			lines.append(line.left(300))
	return lines.slice(maxi(0, lines.size() - LINES))


## What a crash left in the log, as `{ what, frames }`.
static func crash_in(log_: String) -> Dictionary:
	var out := {"what": "Uchii closed by itself", "frames": []}
	var part := log_.substr(maxi(0, log_.find(": Program crashed")))
	var r := RegEx.create_from_string("Program crashed(?: with signal (\\d+))?").search(log_)
	if r and r.get_string(1) != "":
		out.what += ", signal " + r.get_string(1)
	# Our own scripts say more than Godot's insides.
	for m in RegEx.create_from_string("\\[\\d+\\] (\\w+) \\((res://[^:]+):(\\d+)\\)").search_all(part):
		out.frames.append([m.get_string(2), int(m.get_string(3)), m.get_string(1)])
	for m in RegEx.create_from_string("\\[\\d+\\] [0-9a-f]+ \\(([^)]+)\\)").search_all(part):
		out.frames.append([m.get_string(1).get_slice("+", 0), 0, m.get_string(1)])
	return out
