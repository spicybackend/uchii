class_name NewVersion
extends Node
## Asks GitHub whether there is a newer Uchii: when the player wants to know,
## or by itself now and then if they chose that. It only ever asks. Nothing is
## downloaded or installed, and nothing about the device or the player is sent.
##
## What comes back is not trusted: it has a size limit, every type is checked,
## the notes are only ever text, and the link has to be a page of this
## repository.

## What is known now differs from before.
signal changed
## A look by itself found a version nobody was told about yet.
signal found(version: String)

const PLACE := "https://api.github.com"
## The latest release: GitHub leaves out drafts and pre-releases here.
const PATH := "/repos/spicybackend/uchii/releases/latest"
const PAGES := "https://github.com/spicybackend/uchii/releases"
const FILE := "user://new_version.json"
const PREF := "updates/every"
const EVERY := {"off": 0, "day": 86400, "week": 7 * 86400, "month": 30 * 86400}
const NAMES := {"off": "Off", "day": "Every day", "week": "Every week", "month": "Every month"}
## A look by itself that failed is not repeated before this, whatever happens.
const AGAIN := 86400
## An answer has about 10 KB, most of it about the downloads.
const LARGEST := 512 * 1024
const LONGEST_NOTES := 5000

## How the last look of this session went: "" before one, "looking", "ok",
## "offline", or "trouble" when GitHub was there but gave no good answer.
var how := ""
## Seconds without a sign of life until it stops waiting.
var patience := 12.0
var unix := func() -> int: return int(Time.get_unix_time_from_system())

var _file: String
## `looked` and `tried`: when, in Unix time. `told`: the version the player was
## told about. `version`, `notes` and `link`: the last answer.
var _kept := {"looked": 0, "tried": 0, "told": "", "version": "", "notes": "", "link": ""}
var _request: RommRequest
var _asked := false
var _tried_before := 0


func _init(file := FILE) -> void:
	_file = file
	var j := JSON.new()
	if not FileAccess.file_exists(file) or j.parse(FileAccess.get_file_as_string(file)) != OK or not j.data is Dictionary:
		return
	var was: Dictionary = j.data
	for key: String in ["looked", "tried"]:
		_kept[key] = maxi(0, RommApi.whole(was.get(key)))
	if was.get("told") is String:
		_kept.told = was.told
	# This file can be changed by others too.
	var r: Variant = read({"tag_name": was.get("version"), "body": was.get("notes"), "html_url": was.get("link"), "draft": false, "prerelease": false})
	if r != null:
		_kept.merge(r, true)


## The one this is.
static func own() -> String:
	return str(ProjectSettings.get_setting("application/config/version"))


## `{ version, notes, link }` of a newer one, as far as it is known, or empty.
func newer() -> Dictionary:
	return {"version": _kept.version, "notes": _kept.notes, "link": _kept.link} if is_newer(_kept.version, own()) else {}


## When the last answer came, 0 for never.
func looked_at() -> int:
	return _kept.looked


# ---- when


static func chosen() -> String:
	var every: String = Prefs.read(PREF)
	return every if EVERY.has(every) else "off"


## It is time for a look by itself. A clock that went back does not hold it up.
func is_due() -> bool:
	var every: int = EVERY[chosen()]
	var now: int = unix.call()
	return every > 0 and _is_past(_kept.looked, every, now) and _is_past(_kept.tried, AGAIN, now)


static func _is_past(at: int, wait: int, now: int) -> bool:
	return now - at >= wait or at > now + 86400


## Nothing else goes on now, so this is a good moment.
func rest() -> void:
	if _request == null and is_due():
		_ask(false)


## The player wants to know now.
func look() -> void:
	if _request:
		_asked = true
	else:
		_ask(true)
	how = "looking"
	changed.emit()


## A game starts. A look by itself is made up for later.
func stop() -> void:
	if _request and not _asked:
		_request.finish(true)
		_request = null
		_kept.tried = _tried_before
		_save()


func _ask(asked: bool) -> void:
	_asked = asked
	_tried_before = _kept.tried
	_kept.tried = unix.call()
	if not asked:
		# Before the answer: if Uchii ends meanwhile, it was still a try.
		_save()
	var other := OS.get_environment("UCHII_UPDATES")
	var r := RommRequest.new()
	r.address = other if other != "" else PLACE
	r.path = PATH
	r.headers = PackedStringArray(["User-Agent: Uchii", "Accept: application/vnd.github+json"])
	r.most = LARGEST
	r.patience = patience
	r.patience_all = patience * 2
	r.read = NewVersion.read
	_request = r
	r.start(NewVersion._answered.bind(get_instance_id()))


## Static, as Uchii may be closed by now.
static func _answered(r: RommRequest, id: int) -> void:
	var n := instance_from_id(id) as NewVersion
	if n and n._request == r:
		n._request = null
		r.finish()
		n._take("ok" if r.how == "ok" else "trouble" if r.reached else "offline", r.what)


func _take(result: String, what: Variant) -> void:
	if _asked:
		how = result
	if result == "ok":
		_kept.looked = unix.call()
		_kept.merge(what, true)
		if not newer().is_empty() and _kept.told != _kept.version:
			_kept.told = _kept.version
			if not _asked:
				found.emit(_kept.version)
	_save()
	changed.emit()


func _save() -> void:
	SafeFile.write_text(_file, JSON.stringify(_kept))


func _exit_tree() -> void:
	if _request:
		_request.finish(true)
		_request = null


# ---- what the answer says


## `{ version, notes, link }`, or null for what is no release. Works on a
## thread.
static func read(json: Variant) -> Variant:
	if not json is Dictionary or not json.get("tag_name") is String:
		return null
	for key: String in ["draft", "prerelease"]:
		if not json.get(key) is bool or json[key]:
			return null
	var version: String = json.tag_name.trim_prefix("v")
	if numbers(version).is_empty():
		return null
	var link: Variant = json.get("html_url")
	var is_ours: bool = link is String and RegEx.create_from_string("^%s/tag/v?[0-9]+(?:\\.[0-9]+){2}\\z" % PAGES.replace(".", "\\.")).search(link) != null
	return {"version": version, "notes": plain(json.body) if json.get("body") is String else "", "link": link if is_ours else PAGES + "/latest"}


## The three numbers of a version, or nothing when it is none.
static func numbers(version: String) -> Array:
	var m := RegEx.create_from_string("^([0-9]{1,6})\\.([0-9]{1,6})\\.([0-9]{1,6})\\z").search(version)
	return [int(m.get_string(1)), int(m.get_string(2)), int(m.get_string(3))] if m else []


static func is_newer(one: String, than: String) -> bool:
	var a := numbers(one)
	var b := numbers(than)
	if a.is_empty() or b.is_empty():
		return false
	for i in 3:
		if a[i] != b[i]:
			return a[i] > b[i]
	return false


## The notes without the marks of Markdown, and not longer than anybody reads
## here.
static func plain(text: String) -> String:
	var r := RegEx.new()
	text = text.left(LONGEST_NOTES * 4).replace("\r\n", "\n")
	for one: Array in [
		# Nothing that could move text about or hide it.
		["[\\x00-\\x09\\x0b-\\x1f\\x7f\\x{200b}-\\x{200f}\\x{202a}-\\x{202e}\\x{2066}-\\x{2069}]", ""],
		["!\\[[^\\]\\n]*\\]\\([^)\\n]*\\)", ""], ["\\[([^\\]\\n]+)\\]\\([^)\\n]*\\)", "$1"],
		["(?m)^#{1,6} +", ""], ["(?m)^( *)[-*] +", "$1• "], ["\\*\\*([^*\\n]+)\\*\\*", "$1"], ["`([^`\\n]+)`", "$1"], ["\\n{3,}", "\n\n"],
		# A list stands close to its heading.
		["\\n\\n( *• )", "\n$1"],
	]:
		r.compile(one[0])
		text = r.sub(text, one[1], true)
	text = text.strip_edges()
	if text.length() <= LONGEST_NOTES:
		return text
	text = text.left(LONGEST_NOTES)
	var end := text.rfind("\n")
	return (text.left(end) if end > LONGEST_NOTES / 2.0 else text).strip_edges() + "\n…"
