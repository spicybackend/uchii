class_name PhoneLink
extends Node
## A tiny web page for a phone or computer on the same network, to paste keys
## into. It is open only while the Accounts screen shows, and only at an
## address with a random part, which is new every time.

## `values` by field name.
signal got(service: String, values: Dictionary)

const MOST := 8192
const PATIENCE := 10000

var url := ""
## `{ service: function }` for those with a page of their own after the form is
## sent. The function gives what it says and in how many seconds to look again.
var pages := {}

var _server := TCPServer.new()
var _path := ""
var _open: Array = []
var _icon := PackedByteArray()


func start() -> bool:
	var address := _address()
	if address == "":
		return false
	_path = "/" + Crypto.new().generate_random_bytes(8).hex_encode()
	for port in range(8737, 8747):
		if _server.listen(port) == OK:
			url = "http://%s:%d%s" % [address, port, _path]
			return true
	return false


func _exit_tree() -> void:
	_server.stop()


## This computer on the home network, not on a VPN's or a container's.
static func _address(all: Array = IP.get_local_interfaces()) -> String:
	var found := ""
	for i: Dictionary in all:
		var name_: String = str(i.get("friendly", "")).to_lower() + " " + str(i.get("name", "")).to_lower()
		if ["virbr", "docker", "podman", "tailscale", "veth", "tun", "wg", "zt", "vethernet", "br-"].any(func(p: String) -> bool: return name_.contains(p)):
			continue
		for a: String in i.get("addresses", []):
			if a.begins_with("192.168.") or a.begins_with("10.") or (a.begins_with("172.") and int(a.get_slice(".", 1)) in range(16, 32)):
				if found == "" or name_.contains(" wl") or name_.contains("wi-fi"):
					found = a
	return found


func _process(_delta: float) -> void:
	while _server.is_connection_available():
		var c := _server.take_connection()
		if _open.size() < 8:
			_open.append([c, PackedByteArray(), Time.get_ticks_msec()])
	for one: Array in _open.duplicate():
		var c: StreamPeerTCP = one[0]
		c.poll()
		if c.get_status() != StreamPeerTCP.STATUS_CONNECTED or Time.get_ticks_msec() - one[2] > PATIENCE:
			_open.erase(one)
			c.disconnect_from_host()
			continue
		var n := c.get_available_bytes()
		if n > 0:
			one[1].append_array(c.get_data(mini(n, MOST))[1])
		var request: String = one[1].get_string_from_utf8()
		var reply := icon_for(request)
		if reply.is_empty():
			reply = answer(request).to_utf8_buffer()
		if not reply.is_empty() or one[1].size() > MOST:
			c.put_data(reply)
			_open.erase(one)
			# Closing at once would cut the page off before it has arrived.
			get_tree().create_timer(1.0).timeout.connect(c.disconnect_from_host)


## The reply when `request` asks for the icon of the page, otherwise nothing.
func icon_for(request: String) -> PackedByteArray:
	if not (request.begins_with("GET %s/icon.png " % _path) and request.contains("\r\n\r\n")):
		return PackedByteArray()
	if _icon.is_empty():
		var i := (load("res://icon.svg") as Texture2D).get_image()
		i.resize(128, 128, Image.INTERPOLATE_LANCZOS)
		_icon = i.save_png_to_buffer()
	return _head("200 OK", "image/png", _icon.size()).to_utf8_buffer() + _icon


## The whole reply to `request`, or nothing while more of it is to come.
func answer(request: String) -> String:
	var end := request.find("\r\n\r\n")
	if end < 0:
		return ""
	var first := request.get_slice("\r\n", 0).split(" ")
	if first.size() == 3 and first[0] == "GET" and first[1].begins_with(_path + "/") and pages.has(first[1].trim_prefix(_path + "/")):
		var own: Array = pages[first[1].trim_prefix(_path + "/")].call()
		return _reply("200 OK", own[0], own[1])
	if first.size() < 2 or first[1] != _path:
		return _reply("404 Not Found", "<h1>Nothing here</h1><p>Scan the code on Uchii's screen again.</p>")
	if first[0] == "GET":
		return _reply("200 OK", _form())
	if first[0] != "POST":
		return _reply("405 Method Not Allowed", "")
	var length := 0
	for line in request.left(end).split("\r\n"):
		if line.to_lower().begins_with("content-length:"):
			length = int(line.get_slice(":", 1))
	var body := request.substr(end + 4)
	if body.to_utf8_buffer().size() < mini(length, MOST):
		return ""
	var sent := {}
	for pair in body.split("&"):
		sent[pair.get_slice("=", 0)] = pair.get_slice("=", 1).replace("+", " ").uri_decode()
	var service: String = sent.get("service", "")
	if not Accounts.SERVICES.has(service):
		return _reply("400 Bad Request", "<h1>That did not work</h1>")
	# Only what the form asks for, whatever else was sent.
	var values := {}
	for f: Array in Accounts.asks(service):
		if sent.has(f[0]):
			values[f[0]] = sent[f[0]]
	got.emit(service, values)
	if pages.has(service):
		# Loading that page again does not send the form again.
		return "HTTP/1.1 303 See Other\r\nLocation: %s/%s\r\nContent-Length: 0\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n" % [_path, service]
	return _reply("200 OK", "<h1>Sent to Uchii</h1><p>Its screen shows whether %s accepts it.</p><p><a href='%s'>Add another</a></p>" % [Accounts.SERVICES[service].name, _path])


func _form() -> String:
	var out := "<h1>Uchii accounts</h1>"
	for id: String in Accounts.SERVICES:
		out += form_of(id)
	return out


## `was`: what is in the fields already, by their names.
func form_of(id: String, was := {}) -> String:
	var s: Dictionary = Accounts.SERVICES[id]
	var help := " <a href='%s' target='_blank' rel='noreferrer'>Find your key</a>" % s.where if s.where != "" else " Enter the address you use in your browser, such as romm.local:8080. You approve Uchii there in the next step."
	var out := "<form method='post' action='%s'><h2>%s</h2><p>%s.%s</p><input type='hidden' name='service' value='%s'>" % [_path, s.name, s["for"], help, id]
	for f: Array in Accounts.asks(id):
		out += "<label>%s<input name='%s' required maxlength='200' autocomplete='off' autocapitalize='off' autocorrect='off' spellcheck='false' value='%s'></label>" % [f[1], f[0], str(was.get(f[0], "")).xml_escape(true)]
	return out + "<button>%s</button></form>" % ("Send to Uchii" if s.where != "" else "Connect")


## `again`: the page loads itself again after so many seconds.
func _reply(status: String, inside: String, again := 0) -> String:
	# Whoever does not know the address must not learn it from the icon's.
	var icon := "" if status.begins_with("404") else "<link rel='icon' type='image/png' href='%s/icon.png'>" % _path
	var page := "<!doctype html><html lang='en'><meta charset='utf-8'><meta name='viewport' content='width=device-width,initial-scale=1'><title>Uchii</title>%s<style>body{font:17px/1.5 system-ui,sans-serif;background:#F6EFE9;color:#3B2F33;margin:0 auto;padding:24px 20px;max-width:480px}h1{font-size:28px}h2{font-size:20px;margin:0}form{background:#FFFDFB;border-radius:24px;padding:20px;margin:0 0 20px}label{display:block;margin:12px 0;font-weight:700}input{display:block;width:100%%;box-sizing:border-box;font:inherit;padding:12px 14px;margin-top:4px;border:2px solid #C9B8AD;border-radius:14px;background:#fff;color:inherit}button,.go{display:inline-block;font:inherit;font-weight:800;border:0;border-radius:24px;padding:12px 24px;background:#0AA5DE;color:#2B1710;text-decoration:none}a{color:#0B5F80}</style>%s</html>" % [icon + ("<meta http-equiv='refresh' content='%d'>" % again if again > 0 else ""), inside]
	return _head(status, "text/html; charset=utf-8", page.to_utf8_buffer().size()) + page


static func _head(status: String, kind: String, size: int) -> String:
	return "HTTP/1.1 %s\r\nContent-Type: %s\r\nContent-Length: %d\r\nCache-Control: no-store\r\nReferrer-Policy: no-referrer\r\nConnection: close\r\n\r\n" % [status, kind, size]
