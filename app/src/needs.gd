class_name Needs
## What only the player can do now, worked out from how things are.

## More folders than this are one question.
const MOST := 3


## `does`: what opens for each, `{ ask, ask_all, fix, downloads }`. `ask` gets a
## folder and `fix` a service.
static func list(roms: RomLibrary, download: RommDownload, romm_state: String, does: Dictionary) -> Array[Activity.Need]:
	var out: Array[Activity.Need] = []
	if roms.unclear.size() > MOST:
		out.append(_need("folders", "question", "Which systems are these %d folders for?" % roms.unclear.size(), "Their games wait for your answer", "Answer", does.ask_all))
	else:
		for path: String in roms.unclear:
			var n: int = roms.unclear[path].size()
			out.append(_need("folder/" + path, "question", "Which system is the folder “%s” for?" % path.get_file(), "1 game waits for your answer" if n == 1 else "%d games wait for your answer" % n, "Answer", does.ask.bind(path)))
	for service: String in Trouble.REFUSED:
		if Accounts.is_refused(service):
			var text: Array = Trouble.REFUSED[service]
			out.append(_need("key/" + service, "bad", text[0], text[1], "Fix", does.fix.bind(service)))
	# Before the server was asked there is nothing to say about it, and with a
	# key that is refused the line above says it all.
	var is_out := download != null and download.why_stuck() == "folder"
	if download and not download.is_empty() and download.is_stuck() and (is_out or romm_state not in ["", "ok"]) and not Accounts.is_refused("romm"):
		var n := download.waiting() + 1
		out.append(_need("downloads", "bad", "1 download waits" if n == 1 else "%d downloads wait" % n, RommDownload.ALL_WAIT if is_out else RommWords.long(romm_state), "Try again", does.downloads))
	return out


static func _need(id: String, how: String, title: String, detail: String, word: String, act: Callable) -> Activity.Need:
	var n := Activity.Need.new()
	n.id = id
	n.how = how
	n.title = title
	n.detail = detail
	n.does = word
	n.act = act
	return n
