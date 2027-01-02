extends RefCounted
## Checks for games from the player's own RomM server. scripts/demo_romm.py
## plays that server: it answers like the real one, or badly when told to.

var t: SceneTree
var server := {}
var base := ""
var api: RommApi


func _init(runner: SceneTree) -> void:
	t = runner


func run() -> void:
	addresses()
	reports()
	names_of_systems()
	reading()
	joining()
	matching()
	if not _start():
		t.eq(false, true, "python3 starts scripts/demo_romm.py")
		return
	api = RommApi.new()
	t.root.add_child(api)
	await asking()
	await misbehaving()
	keeping()
	await pairing()
	await phone()
	await screen()
	await library()
	await large()
	api.queue_free()
	OS.set_environment("UCHII_ROMM", "")
	OS.kill(server.pid)


# ---- the stand-in


## On Windows it can be anywhere, and `python3` opens the store.
static func python() -> String:
	var given := OS.get_environment("UCHII_PYTHON")
	return given if given != "" else "python3"


func _start(games := "300") -> bool:
	var script := ProjectSettings.globalize_path("res://").path_join("../scripts/demo_romm.py").simplify_path()
	server = OS.execute_with_pipe(python(), [script, "--port", "0", "--games", games, "--tied"])
	if server.is_empty():
		return false
	base = (server.stdio as FileAccess).get_line().strip_edges()
	return base.begins_with("http://127.0.0.1:")


## Changes how the stand-in behaves, and tells what it was asked.
func _demo(change := "") -> Dictionary:
	var h := HTTPRequest.new()
	t.root.add_child(h)
	h.request(base + "/_demo?" + change)
	var got: Array = await h.request_completed
	h.queue_free()
	return JSON.parse_string((got[3] as PackedByteArray).get_string_from_utf8())


## The longest time between two frames while waiting.
var slowest := 0


func _until(done: Callable, what: String) -> void:
	var end := Time.get_ticks_msec() + (60000 if WindowsEmulators.is_here() else 15000)
	var last := Time.get_ticks_msec()
	while not done.call():
		slowest = maxi(slowest, Time.get_ticks_msec() - last)
		last = Time.get_ticks_msec()
		if Time.get_ticks_msec() > end:
			t.eq("no end", "", what)
			return
		await t.process_frame


## Asks with `call_`, a function and its first arguments: `[how, what]`.
func _wait(call_: Callable) -> Array:
	var got := []
	Callable(call_.get_object(), call_.get_method()).callv(call_.get_bound_arguments() + [func(how: String, what: Variant) -> void: got.append_array([how, what])])
	await _until(func() -> bool: return not got.is_empty(), "an answer comes")
	return got if not got.is_empty() else ["", null]


## A key, as after pairing.
func _key(more := "") -> Dictionary:
	await _demo("interval=1&" + more)
	var p: Array = await _wait(api.pair.bind(base, "a-device"))
	await _demo("approve=last")
	var k: Array = await _wait(api.approved.bind(base, p[1].secret))
	return k[1]


# ---- addresses


func addresses() -> void:
	for pair: Array in [
		["romm.local:8080", ["http://romm.local:8080", "https://romm.local:8080"]],
		["  HTTPS://Games.Example.org/ ", ["https://games.example.org"]],
		["games.example.org", ["https://games.example.org"]],
		["https://example.org:8443/romm/", ["https://example.org:8443/romm", "https://example.org:8443"]],
		["https://example.org/a%20b/", ["https://example.org"]],
		["http://192.168.1.5:8080/login?next=%2F#x", ["http://192.168.1.5:8080/login", "http://192.168.1.5:8080", "https://192.168.1.5:8080/login", "https://192.168.1.5:8080"]],
		["nas", ["http://nas", "https://nas"]],
		["my_nas:443", ["https://my_nas"]],
		["http://[fd00::12]:8080", ["http://[fd00::12]:8080", "https://[fd00::12]:8080"]],
		["100.101.102.103:80", ["http://100.101.102.103", "https://100.101.102.103:80"]],
	]:
		t.eq(RommAddress.read(pair[0]), ["", Array(pair[1], TYPE_STRING, "", null)], "address: " + pair[0])
	for bad: String in ["", " ", "http://", "ftp://nas", "javascript:alert(1)", "http://user:pass@nas", "a b.local", "nas:0", "nas:70000", "nas:80a", "http://nas\r\nX: y", "-nas", "a..b", "2130706433", "0x7f000001", "10.1", "1.2.3.400", "[::zz]", "http://nas'><b>", "x".repeat(80) + ".local"]:
		t.eq(RommAddress.read(bad)[0], "address", "no address: " + bad.left(30).c_escape())
	for far: String in ["http://games.example.org", "http://8.8.8.8:8080", "http://192.168.1.5.example.org", "http://[2001:db8::1]", "http://[fc::1]", "http://local.example.org"]:
		t.eq(RommAddress.read(far)[0], "https", "needs https: " + far)
	for one: Array in [["10.0.0.1", true], ["172.15.0.1", false], ["172.31.0.1", true], ["172.32.0.1", false], ["192.169.0.1", false], ["169.254.3.4", true], ["127.0.0.1", true], ["100.63.0.1", false], ["100.127.0.1", true], ["100.128.0.1", false],
		["romm.lan", true], ["romm.home", true], ["romm.home.arpa", true], ["romm.internal", true], ["mylocal", true], ["romm.notlocal", false], ["[::1]", true], ["[fe80::1]", true], ["[fec0::1]", false], ["[::ffff:192.168.1.1]", false]]:
		t.eq(RommAddress.is_home(one[0]), one[1], "at home: " + one[0])


func reports() -> void:
	t.put("user://none", "")
	Accounts._load()
	Accounts._file.set_value("romm", "address", "http://nas.example:8080")
	for pair: Array in [
		["could not reach nas.example:8080 now", "could not reach <server> now"],
		["and nas.example, too", "and <server>, too"],
		["asked http://nas.example:8080/api/roms", "asked <address><file>"],
		["Bearer rmm_0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef", "Bearer <token>"],
		["code " + "0a".repeat(32), "code <id>"],
		["showing romm:712", "showing romm:<game>"],
	]:
		t.eq(Problems.clean(pair[0]), pair[1], "clean: " + pair[0].left(30))
	Accounts._file.set_value("romm", "address", "http://romm:8080")
	t.eq(Problems.clean("res://src/romm/romm_api.gd:12 at romm"), "res://src/romm/romm_api.gd:12 at <server>", "a server called like our folder")
	Accounts._file.erase_section("romm")


# ---- asking


func asking() -> void:
	t.eq(["http://a", "http://a:80/b", "https://[::1]", "https://[::1]:8"].map(RommAddress.has_port), [false, true, false, true], "a port of its own")
	t.eq(["http://a", "http://a:81/b/c", "https://[fd00::1]", "https://[fd00::1]:8/x"].map(RommAddress.parts), [["a", 80, ""], ["a", 81, "/b/c"], ["fd00::1", 443, ""], ["fd00::1", 8, "/x"]], "the parts of an address")
	t.eq([RommApi.is_old("4.8.1"), RommApi.is_old("5.0.0"), RommApi.is_old("5.6.0-alpha.1"), RommApi.is_old("12.0"), RommApi.is_old("development")], [true, false, false, false, false], "which versions are too old")
	t.eq(await _wait(api.hello.bind(base)), ["ok", "5.5.2"], "it says its version")
	await _demo("version=4.9.0")
	t.eq(await _wait(api.hello.bind(base)), ["old", "4.9.0"], "an old one is told apart")
	await _demo("version=5.5.2")
	var p: Array = await _wait(api.pair.bind(base, "a-device"))
	t.eq([p[0], p[1].path, p[1].seconds, p[1].every], ["ok", "/pair/device?user_code=" + p[1].code, 600, 5], "pairing starts")
	t.eq(await _wait(api.approved.bind(base, p[1].secret)), ["waiting", null], "nobody approved yet")
	t.eq((await _wait(api.approved.bind(base, p[1].secret)))[0], "slow", "asked too soon")
	await _demo("deny=last")
	t.eq((await _wait(api.approved.bind(base, p[1].secret)))[0], "denied", "the player said no")
	t.eq((await _wait(api.approved.bind(base, "0".repeat(64))))[0], "expired", "a code nobody knows")
	for version: String in ["5.5.2", "5.0.0"]:
		await _demo("version=" + version)
		var k := await _key()
		t.eq([k.token.length(), k.scopes, k.id != ""], [68, ["platforms.read", "roms.read"], version == "5.5.2"], "a key of " + version)
		Accounts._file.set_value("romm", "address", base)
		Accounts._file.set_value("romm", "token", k.token)
		var names: Callable = func(json: Variant) -> Variant: return json.size() if json is Array else null
		t.eq((await _wait(api.platforms.bind(names)))[0], "ok", "it opens the list")
		t.eq((await _wait(api.numbers.bind(names)))[0], "ok", "and the numbers")
		t.eq((await _wait(api.sign_out.bind(base, k.token, k.id)))[0], "ok" if version == "5.5.2" else "refused", "only the newer one lets it sign out: " + version)
		await _demo("dead=1")
		t.eq((await _wait(api.platforms.bind(names)))[0], "refused", "a dead key is noticed on " + version)
		await _demo("dead=0")
	await _demo("version=5.5.2")
	Accounts._file.set_value("romm", "token", (await _key()).token)
	var page := await _wait(api.games.bind(250, "", func(json: Variant) -> Variant: return [json.offset, json.limit, json.items.size() > 0, json.items[0].id]))
	t.eq(page, ["ok", [250.0, 250.0, true, 251.0]], "the second page, by number")
	t.eq((await _wait(api.games.bind(0, "2099-01-01T00:00:00+00:00", func(json: Variant) -> Variant: return json.total)))[1], 0.0, "only what changed since then")
	await _demo("forget=1")
	var path := "/assets/romm/resources/roms/1/2/cover/small.png?ts=2026-12-01 00:00:02"
	var got: Array = await _wait(api.picture.bind(path))
	var image := Image.new()
	t.eq([got[0], image.load_png_from_buffer(got[1])], ["ok", OK], "a cover")
	t.eq((await _demo()).asked.map(func(a: Dictionary) -> Array: return [a.path, a.token]), [[path, false]], "asked for without the key")
	for bad: String in ["", "/api/roms", "https://example.org/x.png", "/assets/romm/resources/../../../api/x", "/assets/romm/resources/%2e%2e/x"]:
		t.eq((await _wait(api.picture.bind(bad)))[0], "broken", "no cover: " + bad)
	t.eq(RommApi._file_path(12, "Émile & Co #1 (World).sfc"), "/api/roms/12/files/content/%C3%89mile%20%26%20Co%20%231%20%28World%29.sfc", "where a file is")
	await fetching()


## What the next step, downloading, needs from the stand-in.
func fetching() -> void:
	var one: Array = await _wait(api.games.bind(0, "", func(json: Variant) -> Variant: return json.items[0].files[0]))
	var f: Dictionary = one[1]
	var whole := await _file(f, [])
	t.eq([whole[0], whole[1].size(), _md5(whole[1])], [200, int(f.file_size_bytes), f.md5_hash], "a whole file")
	var part := await _file(f, ["Range: bytes=100-"])
	t.eq([part[0], part[1] == whole[1].slice(100)], [206, true], "the rest of one")
	await _demo("norange=1")
	t.eq((await _file(f, ["Range: bytes=100-"]))[0], 200, "a server that cannot do that")
	await _demo("norange=0&cut=300")
	t.eq((await _file(f, []))[2] == HTTPRequest.RESULT_SUCCESS, false, "a download that breaks off")
	t.eq((await _file(f, []))[1].size(), int(f.file_size_bytes), "only once")


## What listened to these is over before they are.
func _no_longer(who: Object, all: Array) -> void:
	for s: Signal in all:
		for c: Dictionary in s.get_connections():
			if c.callable.get_object() == who:
				s.disconnect(c.callable)


func _file(f: Dictionary, more: Array) -> Array:
	var h := HTTPRequest.new()
	t.root.add_child(h)
	h.request(base + RommApi._file_path(int(f.id), f.file_name), RommApi.headers(Accounts.read("romm", "token")) + PackedStringArray(more))
	var got: Array = await h.request_completed
	h.queue_free()
	return [got[1], got[3], got[0]]


func _md5(bytes: PackedByteArray) -> String:
	var c := HashingContext.new()
	c.start(HashingContext.HASH_MD5)
	c.update(bytes)
	return c.finish().hex_encode()


# ---- a server that behaves badly


func misbehaving() -> void:
	var any: Callable = func(json: Variant) -> Variant: return json if json is Array else null
	# The same server under its other name counts as another host.
	await _demo("forget=1&redirect=" + base.replace("127.0.0.1", "localhost"))
	t.eq([(await _wait(api.platforms.bind(any)))[0], (await _wait(api.hello.bind(base)))[0]], ["moved", "moved"], "a server that moved")
	t.eq((await _demo()).asked.size(), 2, "nobody was asked at the new place, so no key went there")
	await _demo("redirect=")
	await _demo("html=1")
	t.eq([(await _wait(api.hello.bind(base)))[0], (await _wait(api.platforms.bind(any)))[0]], ["other", "broken"], "a web page instead of an answer")
	await _demo("html=0&huge=1")
	t.eq((await _wait(api.platforms.bind(any)))[0], "broken", "an answer that is too large")
	await _demo("huge=0&broken=1")
	t.eq((await _wait(api.platforms.bind(any)))[0] in ["offline", "broken"], true, "an answer cut short")
	await _demo("broken=0&busy=1")
	t.eq((await _wait(api.pair.bind(base, "a-device")))[0], "busy", "asked too often")
	await _demo("busy=0&silent=1")
	api.patience = 0.6
	slowest = 0
	t.eq([(await _wait(api.hello.bind(base)))[0], (await _wait(api.platforms.bind(any)))[0]], ["offline", "offline"], "no answer")
	t.eq(slowest < 300, true, "and the picture does not stop meanwhile")
	await _demo("silent=0&slow=1")
	api.patience = 5.0
	t.eq((await _wait(api.hello.bind(base)))[0], "ok", "a slow one is given time")
	await _demo("slow=0")
	t.eq((await _wait(api.hello.bind("http://127.0.0.1:1")))[0], "offline", "nobody there")
	t.eq((await _wait(api.hello.bind(base.replace("http:", "https:"))))[0] == "unsafe", true, "no HTTPS there")
	slowest = 0
	var gone := RommApi.new()
	t.root.add_child(gone)
	await _demo("silent=1")
	var heard := []
	gone.hello(base, func(how: String, _v: Variant) -> void: heard.append(how))
	await t.create_timer(0.2).timeout
	var from := Time.get_ticks_msec()
	gone.free()
	t.eq([Time.get_ticks_msec() - from < 200, heard], [true, []], "closing Uchii does not wait for a silent server")
	await _demo("silent=0")
	t.eq((await _wait(api.hello.bind(base + "/nothing")))[0], "other", "something else there")
	t.eq([RommApi.outcome(401, false), RommApi.outcome(401, true), RommApi.outcome(403, true), RommApi.outcome(502, true), RommApi.outcome(308, true), RommApi.outcome(422, true)], ["gate", "refused", "refused", "offline", "moved", "other"], "what the numbers mean")
	for json: Variant in [null, [], {}, {"device_code": "0".repeat(64), "user_code": "ABCD2345", "verification_path_complete": "//example.org/?user_code=ABCD2345"}, {"device_code": "0".repeat(64), "user_code": "<b>", "verification_path_complete": "/pair/device?user_code=ABCD2345"}]:
		t.eq(RommApi._pairing(json), null, "no such pairing")
	for json: Variant in [null, {}, {"access_token": 5}, {"access_token": "rmm_1234567890\r\nX: y"}]:
		t.eq(RommApi._key(json), null, "no such key")
	Accounts._file.erase_section("romm")


# ---- connecting


func keeping() -> void:
	var file := FileAccess.get_file_as_string(Accounts.FILE) if FileAccess.file_exists(Accounts.FILE) else ""
	t.put(Accounts.FILE, "[retro]\n\nuser=\"Ann\"\nkey=\"k\"\n")
	Accounts._file = null
	t.eq([Accounts.has("retro"), Accounts.has("romm"), Accounts.read("romm", "address")], [true, false, ""], "a file from before RomM")
	Accounts.write("romm", {"address": "http://nas:8080", "token": "rmm_x"})
	Accounts._file = null
	t.eq([Accounts.has("retro"), Accounts.has("romm"), Accounts.read("romm", "token_id")], [true, true, ""], "both are kept")
	if OS.get_name() != "Windows":
		t.eq(FileAccess.get_unix_permissions(Accounts.FILE), 384, "only this user can read it")
	var id := Accounts.device()
	Accounts.forget("romm")
	Accounts._file = null
	t.eq([Accounts.has("romm"), id.length(), Accounts.device() == id], [false, 32, true], "the made-up name of this copy stays the same")
	Accounts.forget("retro")
	if file != "":
		t.put(Accounts.FILE, file)
		Accounts._file = null


var before := 0.0


func _pair() -> RommPair:
	var p := RommPair.new(api)
	t.root.add_child(p)
	return p


func pairing() -> void:
	var typed := base.trim_prefix("http://")
	await _demo("forget=1&interval=1&version=5.5.2")
	# From the checks before.
	before = (await _demo()).tokens
	var p := _pair()
	var said := []
	p.changed.connect(func() -> void: said.append(p.state))
	var done := [0]
	p.paired.connect(func() -> void: done[0] += 1)
	p.start(typed + "/some/page?x=1")
	await _until(func() -> bool: return p.state == "waiting", "it finds the server")
	t.eq(p.link.begins_with(base + "/pair/device?user_code="), true, "the page to approve it, without what else was typed")
	await _demo("approve=last")
	await _until(func() -> bool: return p.state == "ok", "it is approved")
	t.eq([said, done[0], p.link], [["looking", "waiting", "ok"], 1, ""], "one step after the other")
	t.eq([Accounts.read("romm", "address"), Accounts.read("romm", "token").length(), Accounts.read("romm", "token_id") != ""], [base, 68, true], "what is kept")
	var asked: Array = (await _demo()).asked
	t.eq(asked.any(func(a: Dictionary) -> bool: return a.token), false, "and no key was sent while pairing")
	# The new key cannot be kept: the one from before still counts, also there.
	var had := Accounts.read("romm", "token")
	p.start(typed)
	await _until(func() -> bool: return p.state == "waiting", "once more")
	SafeFile.stand_in = func(_from: String, _to: String) -> Error: return FAILED
	await _demo("approve=last")
	await _until(func() -> bool: return p.state not in ["looking", "waiting"], "it is approved, for nothing")
	SafeFile.stand_in = Callable()
	t.eq([p.state, done[0], Accounts.read("romm", "token") == had], ["unsaved", 1, true], "that is no connection")
	t.eq((await _wait(api.platforms.bind(func(j: Variant) -> Variant: return j)))[0], "ok", "the old key is still good")
	while (await _demo()).tokens > before + 1:
		await t.process_frame
	# Connected once more: the key from before is ended.
	p.repeat()
	await _until(func() -> bool: return p.state == "waiting", "again")
	await _demo("approve=last")
	await _until(func() -> bool: return p.state == "ok", "and again")
	await _until(func() -> bool: return api.is_idle(), "the old key is told")
	t.eq((await _demo()).tokens - before, 1.0, "one key is left on the server")
	p.forget()
	t.eq([p.state, Accounts.has("romm"), Accounts.read("romm", "address"), Accounts.read("romm", "token_id")], ["left_here", false, "", ""], "nothing is left here at once")
	await _until(func() -> bool: return p.state == "left", "then the server knows")
	t.eq((await _demo()).tokens - before, 0.0, "and the key is gone there")
	# 5.0 does not let a key end itself.
	await _demo("version=5.0.0")
	p.start(typed)
	await _until(func() -> bool: return p.state == "waiting", "5.0 pairs too")
	await _demo("approve=last")
	await _until(func() -> bool: return p.state == "ok", "and approves")
	p.forget()
	await _until(func() -> bool: return api.is_idle(), "it answers")
	t.eq([p.state, RommWords.long(p.state).contains("Client API Tokens")], ["left_here", true], "the player is told where to end it")
	await _demo("version=5.5.2")
	await _not_pairing(p, typed)
	p.free()
	# Whoever leaves the screen half way hears nothing more.
	p = _pair()
	p.start(typed)
	p.free()
	await _until(func() -> bool: return api.is_idle(), "the answer comes to nobody")
	t.eq(Accounts.has("romm"), false, "and nothing was kept")


func _not_pairing(p: RommPair, typed: String) -> void:
	for one: Array in [["", "address"], ["http://games.example.org", "https"], ["<b>", "address"]]:
		p.start(one[0])
		t.eq([p.state, p.is_busy()], [one[1], false], "not an address: " + one[0])
	p.start(typed)
	await _until(func() -> bool: return p.state == "waiting", "it waits")
	await _demo("deny=last")
	await _until(func() -> bool: return p.state != "waiting", "it is answered")
	t.eq([p.state, p.can_repeat()], ["denied", true], "the player said no")
	await _demo("fewer=1")
	p.repeat()
	await _until(func() -> bool: return p.state == "waiting", "it waits")
	await _demo("approve=last")
	await _until(func() -> bool: return p.state != "waiting", "it is answered")
	t.eq([p.state, Accounts.has("romm")], ["rights", false], "half of the rights are not enough")
	await _until(func() -> bool: return api.is_idle(), "it answers")
	t.eq((await _demo()).tokens - before, 1.0, "and that key is ended")
	await _demo("fewer=0")
	p.start(typed)
	await _until(func() -> bool: return p.state == "waiting", "it waits")
	var from := Time.get_ticks_msec()
	p.clock = func() -> int: return from + 601 * 1000
	await _until(func() -> bool: return p.state != "waiting", "it is over")
	t.eq(p.state, "expired", "after ten minutes it runs out")
	p.clock = func() -> int: return Time.get_ticks_msec()
	p.start(typed)
	await _until(func() -> bool: return p.state == "waiting", "it waits")
	p.stop()
	await _demo("approve=last&forget=1")
	await t.create_timer(1.3).timeout
	t.eq([p.state, p.link, (await _demo()).asked], ["", "", []], "stopped, it asks no more")
	for bad: Array in [["version=4.8.1", "old", "version=5.5.2"], ["html=1", "other", "html=0"], ["redirect=http://127.0.0.1:1", "moved", "redirect="], ["busy=1", "busy", "busy=0"]]:
		await _demo(bad[0])
		p.start(typed)
		await _until(func() -> bool: return not p.is_busy(), "it ends")
		t.eq(p.state, bad[1], "a server that is: " + bad[1])
		await _demo(bad[2])
	for state: String in ["address", "https", "offline", "unsafe", "moved", "gate", "refused", "busy", "old", "other", "broken", "denied", "expired", "rights", "left", "left_here", "looking", "waiting", "ok", ""]:
		t.eq([RommWords.SHORT.has(state), RommWords.long(state) != ""], [true, true], "there are words for: " + state)


func phone() -> void:
	var link := PhoneLink.new()
	link._path = "/secret"
	var p := _pair()
	link.pages["romm"] = func() -> Array: return RommPhone.page(p, link.form_of("romm", {"address": p.typed}))
	var got := []
	link.got.connect(func(service: String, values: Dictionary) -> void: got.append([service, values]))
	var form := link.answer("GET /secret HTTP/1.1\r\n\r\n")
	t.eq([form.contains("name='address'"), form.contains("name='token'"), form.contains("name='service' value='steamgriddb'"), form.contains("name='service' value='retro'")], [true, false, true, true], "the form asks for an address only, and the others are still there")
	var body := "service=romm&address=romm.local%3A8080&token=rmm_theirs&token_id=1"
	var reply := link.answer("POST /secret HTTP/1.1\r\nContent-Length: %d\r\n\r\n%s" % [body.length(), body])
	t.eq(got, [["romm", {"address": "romm.local:8080"}]], "a key cannot be slipped in")
	t.eq([reply.get_slice("\r\n", 0), reply.contains("\r\nLocation: /secret/romm\r\n")], ["HTTP/1.1 303 See Other", true], "on to the page that waits")
	for wrong: String in ["GET /romm HTTP/1.1", "GET /secret/retro HTTP/1.1", "GET /secret/romm/x HTTP/1.1", "GET /secretromm HTTP/1.1", "POST /secret/romm HTTP/1.1"]:
		var answer := link.answer(wrong + "\r\n\r\n")
		t.eq([answer.get_slice("\r\n", 0), answer.contains("secret")], ["HTTP/1.1 404 Not Found", false], "no page: " + wrong)
	var page := func() -> String: return link.answer("GET /secret/romm HTTP/1.1\r\n\r\n")
	p.state = "looking"
	t.eq([page.call().contains("http-equiv='refresh' content='1'"), page.call().contains("<form")], [true, false], "it looks again by itself")
	p.state = "waiting"
	p.link = "http://nas:8080/pair/device?user_code=ABCD2345"
	t.eq([page.call().contains("href='http://nas:8080/pair/device?user_code=ABCD2345'"), page.call().contains(RommWords.PLAIN)], [true, true], "a button to approve, and a word about http")
	p.link = "https://nas/'><script>&"
	t.eq([page.call().contains("<script>"), page.call().contains(RommWords.PLAIN)], [false, false], "nothing gets into the page through an address")
	p.state = "ok"
	t.eq([page.call().contains("Connected"), page.call().contains("refresh")], [true, false], "then it is done")
	p.state = "other"
	p.typed = "nas'><script>"
	t.eq([page.call().contains("value='nas&apos;&gt;&lt;script&gt;'"), page.call().contains("<script>")], [true, false], "what was typed is there to correct, and is only text")
	t.eq([page.call().contains("<form method='post' action='/secret'>"), page.call().contains("not RomM")], [true, true], "or asks once more")
	link.free()
	p.free()


## The row in Settings > Accounts.
func screen() -> void:
	await _demo("forget=1")
	var romm := RommLibrary.new(LIST)
	romm.api.free()
	romm.api = api
	t.root.add_child(romm)
	var l := AccountsLayer.new({"steamgriddb": func(done: Callable) -> void: done.call("ok"), "retro": func(done: Callable) -> void: done.call("ok"), "romm": api.check}, romm)
	var changes := []
	l.account_changed.connect(func(service: String) -> void: changes.append(service))
	t.root.add_child(l)
	t.eq([l._rows.size(), l.hints()], [3, [["back", "Close"]]], "a row for each")
	l._link.got.emit("romm", {"address": base})
	t.eq([l._id(), l._state.romm, l.hints()[1]], ["romm", "looking", ["options", "Stop"]], "the row of RomM is chosen, and it can be stopped")
	await _until(func() -> bool: return l._state.romm == "waiting", "it waits")
	t.eq(_texts(l).has(l._pair.link), true, "the screen shows where to approve it")
	await _demo("approve=last")
	await _until(func() -> bool: return l._state.romm == "ok", "it is connected")
	t.eq([changes, l.hints()], [["romm"], [["back", "Close"], ["options", "Remove"], ["accept", "Check again"]]], "it can be checked and removed")
	await _demo("dead=1")
	l.press("accept")
	t.eq(l._state.romm, "checking", "it checks")
	await _until(func() -> bool: return l._state.romm != "checking", "it knows")
	t.eq([l._state.romm, _texts(l).has("Connect it again")], ["refused", true], "a dead key")
	await _demo("dead=0")
	l.press("options")
	t.eq([Accounts.has("romm"), changes], [false, ["romm", "romm"]], "removed")
	l.move(Vector2i(0, -1))
	t.eq([l._id(), l._notes[0].text.begins_with("To add or change a key")], ["retro", true], "the words belong to the row")
	Accounts.write("retro", {"user": "Ann", "key": "k"})
	t.eq(l.hints()[1], ["options", "Remove key"], "the others work as before")
	l.press("options")
	t.eq([Accounts.has("retro"), changes[-1]], [false, "retro"], "and are removed as before")
	await _until(func() -> bool: return api.is_idle(), "it answers")
	l.free()
	romm.free()


func _texts(from: Node) -> Array:
	var out := []
	for n in from.find_children("*", "Label", true, false):
		out.append(n.text)
	return out


# ---- the list


const LIST := "user://test-romm/games.json"


func names_of_systems() -> void:
	for one: Array in [["3ds", "", "n3ds"], ["ngc", "", "gc"], ["sms", "", "mastersystem"], ["genesis", "", "megadrive"], ["dc", "", "dreamcast"], ["neogeoaes", "", "neogeo"], ["neogeomvs", "", "neogeo"], ["sega32", "", "sega32x"],
		["sfam", "", "snes"], ["new-nintendo-3ds", "", "n3ds"], ["famicom", "", "nes"], ["nintendo-dsi", "", "nds"], ["fbneo", "", "arcade"], ["mame", "", "mame"], ["psx", "", "psx"], ["segacd", "", "segacd"],
		["something-odd", "snes", "snes"], ["something-odd", "Game Boy", "gb"], ["psvita", "psvita", ""], ["switch", "switch", "switch"], ["switch", "snes", "switch"], ["odd", "nsw", "switch"], ["switch-2", "switch-2", ""], ["neo-geo-cd", "neo-geo-cd", ""], ["", "", ""]]:
		t.eq(RommSystems.of(one[0], one[1]), one[2], "RomM's name: %s in %s" % [one[0], one[1]])
	# Every system has a name there.
	var there := ["3ds", "arcade", "dc", "famicom", "gamegear", "gb", "gba", "gbc", "genesis", "mame", "n64", "nds", "neogeoaes", "ngc", "ps2", "ps3", "psp", "psx", "saturn", "sega32", "segacd", "sms", "snes", "switch", "wii", "wiiu"]
	t.eq(RomSystems.ALL.keys().filter(func(id: String) -> bool: return not there.any(func(s: String) -> bool: return RommSystems.of(s, "") == id)), [], "all of them are found")
	t.eq(RommSystems.read([{"id": 1.0, "slug": "snes", "fs_slug": "x", "rom_count": 5.0}, {"id": 2.0, "slug": "switch", "rom_count": 3.0}, {"id": 3.0, "slug": "psvita", "rom_count": 4.0}, {"id": 4.0, "slug": "xbox", "rom_count": 0.0}, "odd", {"id": "7"}]),
		{"of": {1: "snes", 2: "switch", 3: "", 4: ""}, "systems": 1, "games": 4}, "what is left out is counted, unless it is empty")
	t.eq([RommSystems.read({}), RommSystems.read(null)], [null, null], "no list of systems")


## A game as the server tells it.
func _there(id: int, name_: String, files: Array, more := {}) -> Dictionary:
	var whole := "roms/snes/" + name_
	var out := {"id": float(id), "platform_id": 1.0, "name": "Game %d" % id, "fs_name": name_, "full_path": whole, "updated_at": "2026-12-01T00:00:%02d+00:00" % id, "missing_from_fs": false, "path_cover_small": "", "files": []}
	for f: Array in files:
		var path: String = "roms/snes" if f[0] == "" else (whole + "/" + f[0]).get_base_dir()
		out.files.append({"id": f[1], "file_name": name_ if f[0] == "" else String(f[0]).get_file(), "file_path": path, "file_size_bytes": f[2], "category": f[3] if f.size() > 3 else "game", "md5_hash": "m"})
	out.merge(more, true)
	return out


func _page(items: Array) -> Dictionary:
	return RommList.read_page({"items": items, "total": float(items.size())}, {1: "snes", 2: ""})


func reading() -> void:
	var p := _page([_there(1, "A (World).sfc", [["", 11.0, 5.0]]), _there(2, "B", [["B.cue", 12.0, 5.0], ["sub/B.bin", 13.0, 7.0], ["manual/B.pdf", 14.0, 9.0, "manual"], ["C.bin", 15.0, 1.0, null]], {"path_cover_small": "/assets/romm/resources/x.png?ts=1"})])
	t.eq(p.games[1], {"id": 1, "title": "Game 1", "system": "snes", "name": "A (World).sfc", "folder": false, "files": [[11, "A (World).sfc", 5, "m"]], "cover": ""}, "a game of one file")
	t.eq([p.games[2].files.map(func(f: Array) -> String: return f[1]), p.games[2].folder, p.games[2].cover], [["B.cue", "sub/B.bin", "C.bin"], true, "/assets/romm/resources/x.png?ts=1"], "one in a folder, without its manual")
	t.eq([p.count, p.total, p.newest], [2, 2, "2026-12-01T00:00:02+00:00"], "how many, and the last change")
	var g := RommGame.from(p.games[2])
	t.eq([g.key(), g.size, g.store_name(), g.fits(), g.in_folder], ["romm:2", 13, "Super Nintendo", true, true], "as Uchii has games")
	t.eq(RommGame.from(_page([_there(3, "A.rar", [["", 1.0, 5.0]])]).games[3]).fits(), false, "Uchii would not show this file")
	for bad: String in ["../A.sfc", "..", ".hidden.sfc", "a/b.sfc", "a\\b.sfc", "a\nb.sfc", "a\u007f.sfc", "", " ", "x".repeat(252) + ".sfc"]:
		t.eq([RommList.is_safe(bad), _page([_there(1, bad, [["", 1.0, 5.0]])]).left], [false, {1: "name"}], "no file name: " + bad.left(20).c_escape())
	for good: String in ["Émile's Garden (France).sfc", "Wait... What (World).sfc", "ゲーム.sfc", "A & B; $(x) [!].sfc", "x".repeat(250) + ".sfc"]:
		t.eq(RommList.is_safe(good), true, "a file name: " + good.left(20))
	for hidden: String in [".DS_Store", "._Fine.chd", "sub/.hidden/More.chd", "..more"]:
		var h := _page([_there(1, "Folder", [["Fine.chd", 1.0, 5.0], [hidden, 2.0, 5.0]])])
		t.eq([h.left, h.games[1].files.map(func(f: Array) -> String: return f[1])], [{}, ["Fine.chd"]], "something hidden in it is passed over: " + hidden)
	t.eq(_page([_there(1, "Folder", [[".DS_Store", 1.0, 5.0]])]).left, {1: "empty"}, "and is no game by itself")
	t.eq([".a", "b/.c", "a", "..", "./a", ".a\\b", ".a/../b", ".a\n", "."].map(RommList.is_hidden), [true, true, false, false, false, false, false, false, false], "hidden, but not dangerous")
	for inside: String in ["../../Out.chd", "../Out.chd", "sub/../../Out.chd", ".hidden/../../Out.chd", "sub/./Out.chd", ".Out\nx.chd"]:
		t.eq(_page([_there(1, "Folder", [["Fine.chd", 1.0, 5.0], [inside, 2.0, 5.0]])]).left, {1: "name"}, "one bad name in it: " + inside)
	t.eq(_page([_there(1, "A.sfc", [["", 1.0, 5.0]], {"missing_from_fs": true}), _there(2, "B.sfc", []), _there(3, "C.sfc", [["", 1.0, 5.0]], {"platform_id": 2.0}), _there(4, "D.sfc", [["", 1.0, 5.0]], {"platform_id": 99.0}), _there(5, "E.sfc", [["", 1.0, 5.0]], {"full_path": "/etc/passwd"}), "odd", {}]).left,
		{1: "gone", 2: "empty", 3: "system", 4: "system", 5: "name"}, "why a game is left out")
	t.eq(_page([_there(1, "A.sfc", [["", 1.0, -5.0]], {"name": "Two\nlines", "path_cover_small": "https://example.org/x.png"})]).games[1].values().slice(1, 2) + [_page([_there(1, "A.sfc", [["", 1.0, -5.0]], {"path_cover_small": "https://example.org/x.png"})]).games[1].cover], ["Twolines", ""], "a title is one line, and a cover comes from the server only")
	t.eq(_page([_there(1, "A Game (World).sfc", [["", 1.0, 5.0]], {"name": null, "updated_at": 5})]).games[1].title, "A Game", "without a title the file has one")
	for json: Variant in [null, [], {}, {"items": {}}]:
		t.eq(RommList.read_page(json, {}), null, "no page of games")


func joining() -> void:
	var five := range(1, 6).map(func(i: int) -> Dictionary: return _there(i, "G%d.sfc" % i, [["", float(i), 5.0]]))
	var all := {1: true, 2: true, 3: true, 4: true, 5: true}
	var l := RommList.new().with([_page(five.slice(0, 3)), _page(five.slice(3))], all, true, 1000)
	t.eq([l.games.size(), l.newest, l.whole_at, l.since()], [5, "2026-12-01T00:00:05+00:00", 1000, "2026-12-01T00:00:00+00:00"], "from two pages")
	var next := l.with([_page([_there(2, "G2.sfc", [["", 2.0, 5.0]], {"name": "New name"}), _there(3, "G3.sfc", [["", 3.0, 5.0]], {"missing_from_fs": true}), _there(6, "G6.sfc", [["", 6.0, 5.0]])])], {1: true, 2: true, 3: true, 5: true, 6: true}, false, 2000)
	t.eq([next.games.keys(), next.games[2].title, next.left, next.whole_at, next.newest], [[1, 2, 5, 6], "New name", {3: "gone"}, 1000, "2026-12-01T00:00:06+00:00"], "changed, lost, removed and new")
	t.eq(l.games.size(), 5, "the list before is not touched")
	t.eq(next.with([_page([_there(3, "G3.sfc", [["", 3.0, 5.0]])])], {1: true, 2: true, 3: true, 5: true, 6: true}, false, 3000).left, {}, "a lost file came back")
	t.eq(next.with([], {1: true, 2: true, 3: true, 5: true, 6: true, 7: true}, false, 3000).whole_at, 0, "one we never heard of: ask for everything next time")
	t.eq(next.with([_page(five.slice(0, 1))], {1: true}, true, 3000).games.keys(), [1], "a whole look starts from nothing")
	next.systems_left = 3
	next.games_left = 9
	DirAccess.make_dir_recursive_absolute(LIST.get_base_dir())
	t.eq(next.save(LIST), true, "it is written")
	var back := RommList.read(LIST)
	t.eq([back.games, back.left, back.newest, back.whole_at, back.systems_left, back.games_left], [next.games, next.left, next.newest, 1000, 3, 9], "and read again as it was")
	var text := FileAccess.get_file_as_string(LIST)
	t.put(LIST, text.replace(RommList.version(), "1 0.0.1"))
	t.eq([RommList.read(LIST).games.size(), RommList.read(LIST).whole_at], [4, 0], "another Uchii wrote it: shown, but asked for again")
	for bad: String in ["", "{", "[]", text.left(200), text.replace("G6.sfc", "../G6.sfc"), text.replace("\"snes\"", "\"none\""), text.replace("\"version\":\"1", "\"version\":\"9")]:
		t.put(LIST, bad)
		t.eq(RommList.read(LIST).games.size(), 0, "a broken list counts for nothing")
	DirAccess.remove_absolute(LIST)
	t.eq(RommList.read(LIST).games.size(), 0, "and so does none")


func matching() -> void:
	var base_ := OS.get_user_data_dir() + "/test-romm/roms"
	for f: String in ["snes/A.sfc", "snes/B.sfc", "gb/C.sfc", "snes/Disc game/D1.chd", "snes/Disc game/D2.chd", "snes/Disc game/Disc game.m3u", "snes/Half/H1.chd", "snes/loose/L1.chd", "snes/loose/L2.chd", "snes/Deep/code/x.rpx", "snes/Deep/meta/y.xml", "ps3/Whole/PS3_GAME/z.bin"]:
		t.put(base_ + "/" + f, "12345")
	var l := RommList.new().with([_page([
		_there(1, "A.sfc", [["", 1.0, 5.0]]), _there(2, "B.sfc", [["", 2.0, 6.0]]), _there(3, "C.sfc", [["", 3.0, 5.0]]), _there(4, "a.sfc", [["", 4.0, 5.0]]),
		_there(5, "Disc game", [["D1.chd", 5.0, 5.0], ["D2.chd", 6.0, 5.0]]), _there(6, "Half", [["H1.chd", 7.0, 5.0], ["H2.chd", 8.0, 5.0]]),
		_there(7, "Other name", [["L1.chd", 9.0, 5.0], ["L2.chd", 10.0, 5.0]]), _there(8, "Deep", [["code/x.rpx", 11.0, 5.0], ["meta/y.xml", 12.0, 5.0]]),
	])], {}, true, 1)
	t.eq(l.games.size(), 0, "nothing is left without numbers")
	var numbers := {}
	for i in range(1, 9):
		numbers[i] = true
	l = RommList.new().with([_page([
		_there(1, "A.sfc", [["", 1.0, 5.0]]), _there(2, "B.sfc", [["", 2.0, 6.0]]), _there(3, "C.sfc", [["", 3.0, 5.0]]), _there(4, "a.sfc", [["", 4.0, 5.0]]),
		_there(5, "Disc game", [["D1.chd", 5.0, 5.0], ["D2.chd", 6.0, 5.0]]), _there(6, "Half", [["H1.chd", 7.0, 5.0], ["H2.chd", 8.0, 5.0]]),
		_there(7, "Other name", [["L1.chd", 9.0, 5.0], ["L2.chd", 10.0, 5.0]]), _there(8, "Deep", [["code/x.rpx", 11.0, 5.0], ["meta/y.xml", 12.0, 5.0]]),
	])], numbers, true, 1)
	var local := []
	for one: Array in [["snes", "snes/A.sfc"], ["snes", "snes/B.sfc"], ["gb", "gb/C.sfc"], ["snes", "snes/Disc game/Disc game.m3u"], ["snes", "snes/Half/H1.chd"], ["snes", "snes/loose/L1.chd"], ["snes", "snes/Deep/code/x.rpx"], ["ps3", "ps3/Whole"]]:
		local.append([one[0], base_ + "/" + one[1], "rom:" + one[1]])
	t.eq(l.here(local), {1: "rom:snes/A.sfc", 5: "rom:snes/Disc game/Disc game.m3u", 7: "rom:snes/loose/L1.chd", 8: "rom:snes/Deep/code/x.rpx"}, "the same system, names and sizes, and all of its files")
	t.eq(l.missing(l.here(local)).snes.map(func(g: Game) -> String: return g.id), ["2", "3", "4", "6"], "the rest is only on the server")
	l.games = {9: {"id": 9, "title": "W", "system": "ps3", "name": "Whole", "folder": true, "files": [[1, "PS3_GAME/z.bin", 5, ""]], "cover": ""}}
	t.eq([l.here(local), RommGame.from(l.games[9]).fits()], [{9: "rom:ps3/Whole"}, true], "a game that is a folder")
	t.wipe(base_)


## As after connecting: a key, and the library in the tree.
func _library(address := base) -> RommLibrary:
	var k := await _key()
	Accounts.write("romm", {"address": address, "token": k.token, "token_id": k.id})
	return _start_library()


func _start_library() -> RommLibrary:
	var l := RommLibrary.new(LIST)
	t.root.add_child(l)
	l.use_local([] as Array[Game])
	return l


func _over(l: RommLibrary) -> String:
	var how := [""]
	l.ended.connect(func(h: String) -> void: how[0] = h, CONNECT_ONE_SHOT)
	await _until(func() -> bool: return how[0] != "", "a look ends")
	return how[0]


func _asked_games() -> Array:
	return (await _demo()).asked.map(func(a: Dictionary) -> String: return a.path).filter(func(p: String) -> bool: return p.begins_with("/api/roms?"))


func library() -> void:
	DirAccess.remove_absolute(LIST)
	await _demo("version=5.5.2&forget=1")
	var l := await _library()
	var far := []
	l.going.connect(func(done: int, of: int) -> void: far.append([done, of]))
	t.eq(await _over(l), "ok", "the first look")
	t.eq([l.count(), l.count_here(), l.left_out(), far], [294, 0, {"systems": 1, "games": 6, "names": 0}, [[250, 300]]], "all games but those of one system")
	t.eq(l.systems(), ["snes", "n64", "gba", "gc", "switch", "psx", "megadrive", "sega32x"], "the systems, in our order")
	t.eq([l.of("snes").size(), l.of("snes")[0] is RommGame, l.of("switch").size(), l.of("nes")], [105, true, 6, []], "two of theirs can be one of ours")
	t.eq((await _asked_games()).size(), 2, "250 at a time")
	t.eq(RommWords.found(l), "Uchii found 294 games on your server. 1 system there is not in Uchii yet.", "what the player reads")
	# Only what changed.
	await _demo("forget=1&add=Brand%20New&gone=1&delete=2")
	l.look()
	t.eq(await _over(l), "ok", "the second look")
	var asked := await _asked_games()
	t.eq([asked.size(), asked[0].contains("updated_after=2026-12-01T00:0"), l.count(), far.size()], [1, true, 293, 1], "one question for what changed, and the removed ones are gone")
	t.eq([l.of("snes").any(func(g: Game) -> bool: return g.title == "Brand New"), l.of("snes").any(func(g: Game) -> bool: return g.id in ["1", "2"])], [true, false], "new, lost and removed")
	await _bad_names(l)
	await _with_local(l)
	await _without_server(l)
	l.forget()
	t.eq([l.count(), l.systems(), FileAccess.file_exists(LIST)], [0, [], false], "forgotten")
	# Removed while a look is on its way: it must not come back.
	l.look()
	await _until(func() -> bool: return l._pages.size() > 0, "it has a page")
	l.forget()
	await _until(func() -> bool: return l.api.is_idle(), "the last answer")
	for i in 20:
		await t.process_frame
	t.eq([l.count(), FileAccess.file_exists(LIST), FileAccess.file_exists(LIST + ".new")], [0, false, false], "and stays so")
	l._join(l.get_instance_id(), l._turn - 1, RommList.new(), {"systems": 0, "games": 0}, [], {}, true, LIST, [])
	await t.process_frame
	await t.process_frame
	t.eq([FileAccess.file_exists(LIST), FileAccess.file_exists(LIST + ".new")], [false, false], "also when it was just being written")
	l.free()
	Accounts.forget("romm")


func _bad_names(l: RommLibrary) -> void:
	await _demo("bad=1")
	l.look()
	await _over(l)
	t.eq([l.count(), l.left_out().names], [293, 8], "games with bad names are left out, and counted")
	t.eq(RommWords.found(l).ends_with("8 more games have a name it cannot use."), true, "and told")


func _with_local(l: RommLibrary) -> void:
	var one := l.of("gba")[0] as RommGame
	var path := OS.get_user_data_dir() + "/test-romm/roms/gba/" + one.name_there
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var bytes := PackedByteArray()
	bytes.resize(one.size)
	FileAccess.open(path, FileAccess.WRITE).store_buffer(bytes)
	var g := Game.new()
	g.store = "rom"
	g.id = "gba-x"
	g.system = "gba"
	g.path = path
	var count := l.of("gba").size()
	l.use_local([g] as Array[Game])
	await _until(func() -> bool: return l.count_here() == 1, "it is found here")
	t.eq([l.of("gba").size(), l.of("gba").any(func(o: Game) -> bool: return o.id == one.id), l.count()], [count - 1, false, 293], "a game that is here is not offered twice")
	t.eq(FileAccess.get_file_as_bytes(path) == bytes, true, "and not touched")
	l.look()
	await _over(l)
	t.eq(l.count_here(), 1, "also after another look")
	l.use_local([] as Array[Game])
	await _until(func() -> bool: return l.count_here() == 0, "it was deleted here")
	t.eq(l.of("gba").size(), count, "and is offered again")
	t.wipe(OS.get_user_data_dir() + "/test-romm/roms")


func _without_server(l: RommLibrary) -> void:
	l.paused = true
	await _demo("forget=1")
	l.look()
	await t.create_timer(0.3).timeout
	t.eq(await _asked_games(), [], "during a game the list waits")
	l.paused = false
	t.eq(await _over(l), "ok", "and goes on afterwards")
	for one: Array in [["dead=1", "refused", "dead=0"], ["html=1", "broken", "html=0"], ["redirect=http://127.0.0.1:1", "moved", "redirect="]]:
		await _demo(one[0])
		l.look()
		t.eq([await _over(l), l.state, l.count(), l._busy], [one[1], one[1], 293, false], "the list stays when the server is: " + one[1])
		await _demo(one[2])
	# Uchii starts again, and there is no server.
	OS.set_environment("UCHII_ROMM", "http://127.0.0.1:1")
	var again := _start_library()
	t.eq(await _over(again), "offline", "nobody there")
	# The list is compared with the games here on a worker, which can take
	# longer than nobody takes to answer.
	await _until(func() -> bool: return not again.of("snes").is_empty(), "the list is ready")
	t.eq([again.count(), again.of("snes").size(), again.of("snes")[0].title == l.of("snes")[0].title], [293, l.of("snes").size(), true], "the list from last time is")
	again.free()
	OS.set_environment("UCHII_ROMM", "")
	await _demo("forget=1")
	again = _start_library()
	await _over(again)
	t.eq((await _asked_games()).size(), 1, "with the server it asks only for changes")
	again._list.whole_at -= RommLibrary.WEEK + 10
	again.look()
	await _over(again)
	t.eq((await _asked_games()).size(), 3, "and once a week for everything")
	again.free()


## Many games must not stop the picture.
func large() -> void:
	OS.kill(server.pid)
	if not _start("6000"):
		t.eq(false, true, "a large one starts")
		return
	var l := await _library()
	slowest = 0
	t.eq(await _over(l), "ok", "a large library")
	t.eq(l.count(), 5880, "all of it")
	t.eq(slowest < 150, true, "no frame takes long, the longest %d ms" % slowest)
	print("a list of 6000 games: the longest frame took %d ms" % slowest)
	l.forget()
	l.free()
	Accounts.forget("romm")
