class_name ReportLink
extends PhoneLink
## The page a phone gets for a report: the text, and a button that opens it as
## an issue on GitHub, where the player can write more. It takes nothing back.

const ISSUES := "https://github.com/spicybackend/uchii/issues/new"
## GitHub turns down longer addresses.
const LONGEST := 6000

var kind := ""
var text := ""


func _form() -> String:
	return "<h1>Report a problem</h1><p>Open it on GitHub, say what happened, and send it there. You need a GitHub account, and anyone can read it.</p><p><a href='%s' style='display:inline-block;font-weight:800;border-radius:24px;padding:12px 24px;background:#0AA5DE;color:#2B1710;text-decoration:none'>Open on GitHub</a></p><h2>What it says</h2><pre style='white-space:pre-wrap;overflow-wrap:anywhere;font-size:13px;background:#FFFDFB;border-radius:24px;padding:20px'>%s</pre>" % [issue(kind, text).xml_escape(true), text.xml_escape(true)]


## The address of a new issue with the report in it. The start of the log goes
## first when it is too long.
static func issue(about: String, report: String) -> String:
	var lines := report.split("\n")
	var from := report.get_slice("\nLog:\n", 0).split("\n").size() + 1
	while true:
		var url := "%s?title=%s&body=%s" % [ISSUES, about.uri_encode(), ("What happened:\n\n\n```\n%s\n```" % "\n".join(lines)).uri_encode()]
		if url.length() <= LONGEST or lines.is_empty():
			return url
		lines.remove_at(mini(from, lines.size() - 1))
	return ISSUES


func answer(request: String) -> String:
	return super(request) if not request.begins_with("POST") or not request.contains("\r\n\r\n") else _reply("405 Method Not Allowed", "")
