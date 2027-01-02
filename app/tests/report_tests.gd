extends RefCounted
## Reports: what they say, what they leave out, and when anything is sent.

var t: Object


func _init(tests: Object) -> void:
	t = tests


func run() -> void:
	cleaning()
	noticing()
	sending()
	phone()


func cleaning() -> void:
	Accounts.write("steamgriddb", {"key": "s3cretkey"})
	for pair: Array in [
		["No file '/home/ann/roms/snes/Made up (World).sfc' here", "No file '<file>' here"],
		["open user://saves/gb/Made up.srm", "open <file>"],
		["C:\\Users\\Ann\\Games\\made up.iso", "<file>"],
		["res://src/main.gd:12 _ready", "res://src/main.gd:12 _ready"],
		["asked https://example.org/x?key=1 twice", "asked <address> twice"],
		["key is s3cretkey.", "key is <key>."],
		["starting rom:snes-0a1b2c", "starting rom:<game>"],
		["starting epic:Quail.One.", "starting epic:<game>."],
		["env com.epicgames.launcher://apps/ab%3Acd%3AQuail?action=launch&silent=true x", "env <address> x"],
		["heroic://launch?appName=Quail&runner=legendary", "<address>"],
		["item 0123456789abcdef0123456789abcdef is odd", "item <id> is odd"],
		["154 ROM games in 1/2 s", "154 ROM games in 1/2 s"],
	]:
		t.eq(Problems.clean(pair[0]), pair[1], "clean: " + pair[0])
	Accounts.forget("steamgriddb")
	t.eq(Array(Problems.last_lines("Supported video codecs:\n\tdecode h264\n\t  codec: x\n\nUchii 1\nstarting steam:12")), ["Uchii 1", "starting steam:<game>"], "the log without what does not matter")


func noticing() -> void:
	Problems.all.clear()
	for i in 3:
		Problems.note("Invalid call at /home/ann/x/y.gd", [["res://src/a.gd", 5, "b"], ["res://src/c.gd", 9, "d"]])
	t.eq([Problems.all.size(), Problems.all[0].what], [1, "Invalid call at <file>"], "the same problem once")
	for i in 30:
		Problems.note("n", [["res://src/a.gd", i + 10, "b"]])
	t.eq(Problems.all.size(), Problems.MOST, "not without end")
	var text := Problems.report("Something else")
	t.eq([text.begins_with("About: Something else\nUchii: "), text.contains("  res://src/c.gd:9 d")], [true, true], "the report says where it was")
	Problems.all.clear()

	t.eq([Problems.outcome("a\nhandle_crash: Program crashed with signal 11\n"), Problems.outcome("SCRIPT ERROR: x"), Problems.outcome("Uchii 1\nERROR: y")], ["crash", "error", ""], "how a session went")
	Problems.begin()
	t.eq(Problems.before, "", "the first start has nothing before it")
	t.put("user://logs/godot2026-01-01T00.00.00.log", "SCRIPT ERROR: x")
	t.put("user://logs/godot2026-01-02T00.00.00.log", CRASH)
	t.put("user://logs/panel.log", "SCRIPT ERROR: y")
	Problems.begin()
	t.eq([Problems.before, Problems.log_before], ["crash", CRASH], "a crash counts for more")
	# Uchii is closed before the question was shown: the log is older than the next start.
	var later := func() -> void:
		var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Problems.NOTE))
		j.at += 1000
		t.put(Problems.NOTE, JSON.stringify(j))
		Problems.before = ""
		Problems.log_before = ""
		Problems.begin()
	later.call()
	t.eq([Problems.before, Problems.log_before], ["crash", CRASH], "a crash nobody was asked about is still known")
	later.call()
	t.eq(Problems.before, "crash", "also after one more start")
	Problems.settled()
	later.call()
	t.eq(Problems.before, "", "but not once the player was asked")
	var c := Problems.crash_in(CRASH)
	t.eq(c, {"what": "Uchii closed by itself, signal 11", "frames": [["res://src/main.gd", 12, "_start"], ["libc.so.6", 0, "libc.so.6+3e6f0"], ["main", 0, "main+167ffe8"]]}, "where it crashed")
	t.eq(Problems.clean(CRASH).contains("ann"), false, "not whose computer")
	Problems.before = ""
	Problems.log_before = ""


const CRASH := """Uchii 1
handle_crash: Program crashed with signal 11
[1] 7ff85f03e6f0 (libc.so.6+3e6f0) - /usr/lib/libc.so.6(+0x3e6f0) [0x7ff85f03e6f0]
[2] 55871669afe8 (main+167ffe8) - /home/ann/.local/lib/uchii/uchii(+0x167ffe8) [0x55871669afe8]
-- END OF C++ BACKTRACE --
GDScript backtrace (most recent call first):
    [0] _start (res://src/main.gd:12)
"""


func sending() -> void:
	t.eq([Prefs.read(Reports.PREF), Reports.is_on()], ["ask", false], "nothing is sent unless the player says so")
	t.eq(Reports.parts("https://abc123@o1.ingest.de.sentry.io/42"), {"url": "https://o1.ingest.de.sentry.io/api/42/envelope/", "key": "abc123"}, "where to")
	t.eq([Reports.parts("off"), Reports.parts(Reports.TO).is_empty()], [{}, false], "our own address is one")
	var made := Reports.problem("“ü”", [["res://src/a.gd", 5, "b"], ["res://src/c.gd", 9, "d"]], "error")
	var lines := Reports.envelope(made).split("\n")
	t.eq([lines.size(), int(JSON.parse_string(lines[1]).length)], [4, lines[2].to_utf8_buffer().size()], "the parts Sentry asks for")
	var frames: Array = made.exception.values[0].stacktrace.frames
	t.eq([frames[-1].filename, frames[-1].lineno], ["src/a.gd", 5], "the innermost is the last")
	t.eq([made.has("server_name"), made.user, made.sdk.settings.infer_ip], [false, {"geo": {"region": "Unknown"}}, "never"], "not who or where")


func phone() -> void:
	var url := ReportLink.issue("The controller", "About: x\n\nLog:\n" + "\n".join(range(2000).map(func(i: int) -> String: return "line %d" % i)))
	t.eq([url.length() <= ReportLink.LONGEST, url.contains("line%201999"), url.contains("About%3A%20x")], [true, true, true], "a long log loses its start")
	var link := ReportLink.new()
	link._path = "/secret"
	link.kind = "x"
	link.text = "<b>'&"
	var page := link.answer("GET /secret HTTP/1.1\r\n\r\n")
	t.eq([page.contains("&lt;b&gt;"), page.contains("<b>")], [true, false], "the text is not part of the page")
	t.eq(link.answer("POST /secret HTTP/1.1\r\n\r\n").get_slice("\r\n", 0), "HTTP/1.1 405 Method Not Allowed", "it takes nothing")
	link.free()
