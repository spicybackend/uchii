class_name HelpSettings
extends SettingsGroup
## Which Uchii this is, whether there is a newer one, where to read more, and
## how to start again.

const GUIDES := "https://uchii.spicybackend.dev/docs/"
const GUIDES_TEXT := "The guides show how everything in Uchii works:

• Install it, add it to Steam, update or remove it
• The controls, and the special buttons of your handheld
• Your home screen, widgets, colours and quick settings
• Emulated games, the emulators for them, BIOS files and saves
• Accounts, and games from your own RomM server
• What Uchii reads, keeps and fetches
• Help when something does not work

Scan the code with your phone to read them there."
## What to do on this system. The guide has the lines to copy.
const HOW_LINUX := "How to update

1. Switch to the desktop and open a terminal.
2. Install Uchii again, the same way as the first time. The guide shows how under “Update or remove”.
3. Open Uchii again. Everything you set up stays."
const HOW_WINDOWS := "How to update

1. Download the file for Windows from the page behind the code.
2. Unpack it, and put it in the place of your Uchii folder.
3. Open Uchii again. Everything you set up stays."
const NOTE := "Reports help to fix Uchii. They say what broke and which device you have, without names of games, files or people."
## The licences that come with a download, and what each is for.
const LICENCES := {
	"Uchii-GPL-3.0": ["Uchii", "GPL 3.0"], "Godot-MIT": ["Godot, which Uchii is made with", "MIT"], "Nunito-OFL": ["Nunito, the letters", "OFL"],
	"Phosphor-MIT": ["Phosphor, the icons", "MIT"], "EIRTeam-MIT": ["Playing trailers", "MIT"], "FFmpeg-notice": ["FFmpeg, for trailers", "LGPL"],
	"LGPL-3.0": ["The licence of FFmpeg", "LGPL 3.0"], "FFmpeg-libraries-notice": ["What is inside FFmpeg", "Notices"], "Godot-COPYRIGHT": ["What is inside Godot", "Notices"],
	"ES-DE-MIT": ["ES-DE, names of systems", "MIT"], "libretro-database-notice": ["BIOS files that are known", "Notice"], "CC-BY-SA-4.0": ["The licence of that list", "CC BY-SA 4.0"],
	"libretro-shaders-notice": ["Screen effects for RetroArch", "GPL"], "mingw-w64-COPYING": ["Uchii's helper for Windows", "ZPL"],
}

## What goes back beside the choices that Prefs keeps, and has to be put to use.
var after_reset := func() -> void: pass
## Opens the setup once more.
var set_up_again := func() -> void: pass

var _news: NewVersion
var _reports: Reports


func _init(tools: SettingsTools, news: NewVersion, reports: Reports) -> void:
	super(tools)
	_news = news
	_reports = reports
	id = "help"
	name = "Help and about"
	icon = "question"
	about = "Which Uchii this is, what is new, and help."


func is_new() -> bool:
	return not _news.newer().is_empty()


func rows() -> Array[SettingRow]:
	var out: Array[SettingRow] = [SettingRow.fact("version", "tag", "Version of Uchii", NewVersion.own(), "Good to know when you ask for help.")]
	if is_new():
		var there := SettingRow.page("new", "sparkle", "Version %s is out" % _news.newer().version, "", open_new, "What is new in it, and how to get it. Uchii never installs it by itself.")
		there.is_new = true
		out.append(there)
	out.append(_look_row())
	var all := NewVersion.EVERY.keys()
	out.append(SettingRow.choice("every", "calendar-blank", "Check by itself", NewVersion.NAMES.values(), all.find(NewVersion.chosen()), func(to: int) -> void: Prefs.write(NewVersion.PREF, all[to]), _every_words()))
	out.append(SettingRow.head("Help"))
	out.append(SettingRow.page("again", "magic-wand", SetupWords.SET_UP_AGAIN, "", func() -> void: set_up_again.call(), SetupWords.SET_UP_AGAIN_SAYS))
	out.append(SettingRow.page("guides", "book-open", "Guides", "", func() -> void:
		_tools.open.call(PaperPage.new("Guides", GUIDES_TEXT, {"link": GUIDES, "below": GUIDES.trim_prefix("https://").trim_suffix("/")}))
	, "How everything works, to read on your phone."))
	out.append(SettingRow.page("problems", "warning-circle", "Problems and reports", "", func() -> void: _tools.menu.call("Problems and reports", _problem_rows, _problem_picked, false, NOTE), "Tell what went wrong. Nothing is sent without your yes."))
	if not licences().is_empty():
		out.append(SettingRow.page("licences", "scroll", "Licences", "", _open_licences, "Uchii is free software. These are its licence and those of what it is made with."))
	out.append(_tools.reset_row("Reset all settings", "Not your games, home screen, accounts or saves", SettingsReset.ALL, SettingsReset.WORDS, func() -> void: after_reset.call(), GameModeStart.is_on()))
	return out


# ---- a newer version


func _look_row() -> SettingRow:
	var r := SettingRow.action("look", "arrows-clockwise", "Look for a new version", "", _news.look, "Uchii asks GitHub, where its downloads are.")
	if _news.looked_at() > 0:
		r.says += " Last time: %s." % Activity.when(_news.looked_at(), int(Time.get_unix_time_from_system()), int(Time.get_time_zone_from_system().bias) * 60).replace("Yesterday", "yesterday")
	match _news.how:
		"looking":
			r.value = "Looking now"
			r.act = Callable()
		"ok": r.value = "You have the newest version" if not is_new() else "Version %s is out" % _news.newer().version
		"offline":
			r.value = "No internet"
			r.says = "Uchii could not reach GitHub. Connect to Wi-Fi, then look again."
		"trouble":
			r.value = "GitHub has trouble"
			r.says = "There is a connection, but no answer Uchii can use. Try again later."
	return r


static func _every_words() -> String:
	if NewVersion.chosen() == "off":
		return "Off: Uchii only asks when you choose it above."
	return "Uchii asks GitHub %s, never during a game, and tells you once about a new version. It installs nothing." % {"day": "once a day", "week": "once a week", "month": "once a month"}[NewVersion.chosen()]


func open_new() -> void:
	var n := _news.newer()
	if n.is_empty():
		return
	var text := "You have version %s.\n\n%s" % [NewVersion.own(), n.notes if n.notes != "" else "What is new is on the page behind the code."]
	_tools.open.call(PaperPage.new("Version %s is out" % n.version, text, {"steps": HOW_WINDOWS if OS.get_name() == "Windows" else HOW_LINUX, "link": n.link, "below": "Scan to open the download page on your phone"}))


# ---- problems


func _problem_rows() -> Array:
	var out := [["report", "paper-plane-tilt", "Report a problem", ""]]
	if Reports.is_possible():
		out.append(["auto", "pulse", "Send one when Uchii breaks", "On" if Reports.is_on() else "Off"])
	return out


func _problem_picked(pick: String) -> void:
	if pick == "auto":
		Prefs.write(Reports.PREF, "off" if Reports.is_on() else "on")
		return
	_tools.menu.call("What is it about?", func() -> Array: return [
		["Uchii closed by itself", "x-circle", "Uchii closed by itself", ""],
		["A game does not start", "play", "A game does not start", ""],
		["Emulated games", "disc", "Emulated games", ""],
		["The controller", "game-controller", "The controller", ""],
		["Something looks wrong", "image", "Something looks wrong", ""],
		["Something else", "question", "Something else", ""],
	], func(kind: String) -> void:
		_tools.close.call()
		_tools.open.call(ReportLayer.new(kind, _reports)))


## Looks how the last session went. `quietly`: what there is to ask waits for
## `ask_back`, as the first setup is going on.
func look_back(quietly := false) -> void:
	Problems.begin()
	if Problems.before == "crash" and Reports.is_on():
		_reports.send_crash()
		Problems.settled()
	if not quietly:
		ask_back()


## After something broke in the last session, until the player has chosen.
func ask_back() -> void:
	if Problems.before != "":
		Problems.settled()
	if Problems.before == "" or Prefs.read(Reports.PREF) != "ask" or not Reports.is_possible():
		return
	var kind := "Uchii closed by itself" if Problems.before == "crash" else "Something went wrong in Uchii"
	_tools.menu.call(kind + " last time", func() -> Array: return [
		["show", "magnifying-glass", "Show me the report", "Nothing is sent yet"],
		["on", "check-circle", "Always send one when Uchii breaks", ""],
		["later", "clock", "Not now", ""],
		["off", "x", "Never ask again", ""],
	], func(pick: String) -> void:
		_tools.close.call()
		match pick:
			"show": _tools.open.call(ReportLayer.new(kind, _reports))
			"on":
				Prefs.write(Reports.PREF, "on")
				_reports.send(kind, Problems.report(kind), Callable())
			"off": Prefs.write(Reports.PREF, "off")
	, false, "Sorry about that. A report helps to fix it. It has no names of games, files or people.")


# ---- licences


static func _licence_folder() -> String:
	return OS.get_executable_path().get_base_dir() + "/licences"


## Their files, without the ending. Only a download has them.
static func licences(from := _licence_folder()) -> Array:
	var files := DirAccess.get_files_at(from) if DirAccess.dir_exists_absolute(from) else PackedStringArray()
	var here := Array(files).filter(func(f: String) -> bool: return f.get_extension() == "txt").map(func(f: String) -> String: return f.get_basename())
	return LICENCES.keys().filter(func(f: String) -> bool: return f in here) + here.filter(func(f: String) -> bool: return not LICENCES.has(f))


func _open_licences() -> void:
	_tools.menu.call("Licences", func() -> Array:
		return licences().map(func(f: String) -> Array:
			var about_: Array = LICENCES.get(f, [f, ""])
			return [f, "scroll", about_[0], about_[1], {"opens": true}])
	, func(f: String) -> void: _tools.open.call(PaperPage.new(LICENCES.get(f, [f])[0], FileAccess.get_file_as_string("%s/%s.txt" % [_licence_folder(), f]))))
