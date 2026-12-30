extends RefCounted
## Checks for the look for a newer version: comparing, what is believed of an
## answer, when it looks by itself, and each way it can go. The answers come
## from a server in here.

const PORT := 47913

var t: SceneTree
var base := OS.get_user_data_dir() + "/test-version"
var now := 1_800_000_000
var said := ""
var asked: Array[String] = []
var _server := TCPServer.new()
var _open: Array = []


func _init(runner: SceneTree) -> void:
	t = runner


func run() -> void:
	OS.execute("rm", ["-rf", base])
	comparing()
	answers()
	notes()
	times()
	kept()
	await looking()
	await by_itself()
	Prefs.remove(NewVersion.PREF)
	OS.execute("rm", ["-rf", base])


func comparing() -> void:
	t.eq(NewVersion.is_newer("0.10.0", "0.9.1"), true, "ten comes after nine")
	t.eq(NewVersion.is_newer("0.9.1", "0.10.0"), false, "and not the other way round")
	t.eq(NewVersion.is_newer("1.0.0", "0.99.99"), true, "the first number counts most")
	t.eq(NewVersion.is_newer("0.3.0", "0.3.0"), false, "the same is not newer")
	t.eq(["", "1.0", "v1.0.0", "1.0.0-beta", "1.0.0\n", "a.b.c", "1.0.0.0", "-1.0.0", "99999999.0.0"].map(NewVersion.numbers), [[], [], [], [], [], [], [], [], []], "what is no version")
	t.eq(NewVersion.numbers(NewVersion.own()).size(), 3, "our own is one")


func _release(version: String, more := {}) -> Dictionary:
	var d := {"tag_name": "v" + version, "html_url": NewVersion.PAGES + "/tag/v" + version, "draft": false, "prerelease": false, "body": "New things"}
	d.merge(more, true)
	return d


func answers() -> void:
	t.eq(NewVersion.read(_release("1.2.3")), {"version": "1.2.3", "notes": "New things", "link": NewVersion.PAGES + "/tag/v1.2.3"}, "a release")
	for odd: Variant in [null, 7, "x", [], {}, _release("1.2.3", {"draft": true}), _release("1.2.3", {"prerelease": true}), _release("1.2.3", {"draft": "no"}), _release("1.2.3", {"tag_name": 5}), _release("1.2.3", {"tag_name": "latest"})]:
		t.eq(NewVersion.read(odd), null, "not a release: %s" % str(odd).left(60))
	var latest := NewVersion.PAGES + "/latest"
	for link: Variant in [null, 7, "https://evil.example/", "http://github.com/spicybackend/uchii/releases/tag/v1.2.3", NewVersion.PAGES + "/tag/v1.2.3/../../../x", NewVersion.PAGES + "/tag/v1.2.3\n", "https://github.com/spicybackend/uchii.evil/releases/tag/v1.2.3", "https://github.com@evil.example/spicybackend/uchii/releases/tag/v1.2.3"]:
		t.eq(NewVersion.read(_release("1.2.3", {"html_url": link})).link, latest, "a link that is not ours: %s" % link)
	t.eq(NewVersion.read(_release("1.2.3", {"body": null})).notes, "", "no notes")


func notes() -> void:
	t.eq(NewVersion.plain("### Added\r\n\r\n- **Big** `thing`, see [here](https://x.y)\n* Two\n\n\n\nEnd ![pic](https://x.y/z.png)"), "Added\n• Big thing, see here\n• Two\n\nEnd", "only text is left")
	t.eq(NewVersion.plain("a\u202eb\u200bc\u0007d"), "abcd", "nothing that hides or turns text")
	var long := NewVersion.plain("A line of some words\n".repeat(2000))
	t.eq([long.length() <= NewVersion.LONGEST_NOTES + 2, long.ends_with("words\n…")], [true, true], "long ones end after a whole line")


func _news(file := "a.json") -> NewVersion:
	var n := NewVersion.new(base + "/" + file)
	n.unix = func() -> int: return now
	n.patience = 0.6
	return n


func times() -> void:
	var n := _news("times.json")
	Prefs.remove(NewVersion.PREF)
	t.eq([NewVersion.chosen(), n.is_due()], ["off", false], "off at first, and then never")
	var due := func(every: String, ago: int) -> bool:
		Prefs.write(NewVersion.PREF, every)
		n._kept.looked = now - ago
		n._kept.tried = now - ago
		return n.is_due()
	t.eq(["day", "week", "month"].map(func(e: String) -> Array: return [due.call(e, NewVersion.EVERY[e] - 60), due.call(e, NewVersion.EVERY[e])]), [[false, true], [false, true], [false, true]], "once in each day, week or month")
	Prefs.write(NewVersion.PREF, "day")
	n._kept.looked = 0
	n._kept.tried = now - 3600
	t.eq(n.is_due(), false, "one that failed is not tried again at once")
	n._kept.tried = now + 40 * 86400
	t.eq(n.is_due(), true, "a clock that was wrong does not stop it for ever")
	Prefs.write(NewVersion.PREF, "odd")
	t.eq(NewVersion.chosen(), "off", "a word nobody knows is off")
	n.free()


func kept() -> void:
	t.put(base + "/odd.json", "{ cut short")
	t.put(base + "/evil.json", JSON.stringify({"looked": "x", "tried": -5, "told": 7, "version": "99.0.0", "notes": "n", "link": "https://evil.example"}))
	var n := _news("odd.json")
	t.eq([n.looked_at(), n.newer()], [0, {}], "a broken file is nothing")
	n.free()
	n = _news("evil.json")
	t.eq([n.looked_at(), n._kept.tried, n.newer().link], [0, 0, NewVersion.PAGES + "/latest"], "and a changed one is not trusted either")
	n.free()


# ---- the server


func _serve() -> void:
	if _server.is_connection_available():
		_open.append([_server.take_connection(), ""])
	for one: Array in _open.duplicate():
		var c: StreamPeerTCP = one[0]
		c.poll()
		if c.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			_open.erase(one)
			continue
		if c.get_available_bytes() > 0:
			one[1] += c.get_utf8_string(c.get_available_bytes())
		if one[1].ends_with("\r\n\r\n") and said != "silent":
			asked.append(one[1])
			var code := 200
			var body := said
			if said.is_valid_int():
				code = int(said)
				body = "{}"
			c.put_data(("HTTP/1.1 %d X\r\nContent-Length: %d\r\nConnection: close\r\n\r\n%s" % [code, body.to_utf8_buffer().size(), body]).to_utf8_buffer())
			one[1] = ""


## Until `n` is done, or for a while.
func _wait(n: NewVersion, most := 5000) -> void:
	var end := Time.get_ticks_msec() + most
	while n._request and Time.get_ticks_msec() < end:
		_serve()
		await t.process_frame


func _look(n: NewVersion, answer: String) -> String:
	said = answer
	n.look()
	await _wait(n)
	return n.how


func looking() -> void:
	OS.set_environment("UCHII_UPDATES", "http://127.0.0.1:%d" % PORT)
	_server.listen(PORT, "127.0.0.1")
	var n := _news("look.json")
	t.root.add_child(n)
	var told := []
	n.found.connect(func(v: String) -> void: told.append(v))
	t.eq([await _look(n, JSON.stringify(_release(NewVersion.own()))), n.newer(), n.looked_at()], ["ok", {}, now], "the same version")
	t.eq([await _look(n, JSON.stringify(_release("0.0.1"))), n.newer()], ["ok", {}], "an older one: ours is the newest")
	t.eq([await _look(n, JSON.stringify(_release("99.0.0"))), n.newer().get("version")], ["ok", "99.0.0"], "a newer one")
	t.eq(told, [], "who asked sees it in the settings, so nobody is told once more")
	var first := asked[0]
	t.eq([first.begins_with("GET /repos/spicybackend/uchii/releases/latest HTTP/1.1"), first.contains("User-Agent: Uchii\r\n"), first.to_lower().contains("cookie") or first.to_lower().contains("authorization")], [true, true, false], "it says who it is and nothing else")
	for bad: String in ["500", "403", "404", "301", "<html>", "[]", JSON.stringify(_release("98.0.0", {"draft": true})), JSON.stringify(_release("98.0.0", {"body": "x".repeat(NewVersion.LARGEST)})), "silent"]:
		t.eq([await _look(n, bad), n.newer().get("version")], ["trouble", "99.0.0"], "trouble at the server: %s" % bad.left(20))
	_server.stop()
	_open.clear()
	OS.set_environment("UCHII_UPDATES", "http://127.0.0.1:9")
	t.eq([await _look(n, ""), n.newer().get("version")], ["offline", "99.0.0"], "no internet, and what was known stays")
	n.queue_free()
	var again := _news("look.json")
	t.eq(again.newer().get("version"), "99.0.0", "it is known after a restart too")
	again.free()


func by_itself() -> void:
	OS.set_environment("UCHII_UPDATES", "http://127.0.0.1:%d" % PORT)
	_server.listen(PORT, "127.0.0.1")
	asked.clear()
	var told := []
	var n := _news("self.json")
	n.found.connect(func(v: String) -> void: told.append(v))
	t.root.add_child(n)
	said = JSON.stringify(_release("99.0.0"))
	Prefs.remove(NewVersion.PREF)
	n.rest()
	t.eq(n._request, null, "off: nothing is asked")
	Prefs.write(NewVersion.PREF, "day")
	n.rest()
	await _wait(n)
	n.rest()
	await _wait(n)
	t.eq([asked.size(), told, n.how], [1, ["99.0.0"], ""], "one question, and it is told")
	now += 86400
	n.rest()
	await _wait(n)
	t.eq([asked.size(), told], [2, ["99.0.0"]], "the next day it asks, but the same version is not told again")
	now += 86400
	said = JSON.stringify(_release("99.1.0"))
	n.rest()
	await _wait(n)
	t.eq(told, ["99.0.0", "99.1.0"], "another one is")
	# A game starts while it asks.
	now += 86400
	said = "silent"
	n.rest()
	t.eq(n._request != null, true, "it asks")
	n.stop()
	t.eq([n._request, n.is_due()], [null, true], "a game ends that, and it is made up for later")
	# Without internet it does not try again and again.
	_server.stop()
	_open.clear()
	OS.set_environment("UCHII_UPDATES", "http://127.0.0.1:9")
	n.rest()
	await _wait(n)
	t.eq([n.is_due(), n.how, told.size()], [false, "", 2], "a try without internet is the only one that day, and quiet")
	OS.set_environment("UCHII_UPDATES", "")
	n.queue_free()
	await t.process_frame
