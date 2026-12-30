class_name RommAddress
## Makes the address a player typed into one Uchii can use, or says what is
## wrong with it. Without HTTPS others on the way can read the key, so that is
## only for a server at home.

## More does not fit in the code the big screen shows for approving.
const LONGEST := 75
## Endings that no server on the internet has.
const HOME: Array[String] = [".local", ".lan", ".home", ".home.arpa", ".internal"]


## `[problem, addresses to try]`, the likelier first. The problem is "",
## "address" when it is none, or "https" when it needs that.
static func read(text: String) -> Array:
	var none: Array[String] = []
	var m := RegEx.create_from_string("^(?i:(https?)://)?(\\[[0-9A-Fa-f:.]+\\]|[A-Za-z0-9._-]+)(?::([0-9]{1,5}))?(/[^?#\\s]*)?(?:[?#]\\S*)?\\z").search(text.strip_edges())
	if m == null:
		return ["address", none]
	var scheme := m.get_string(1).to_lower()
	var host := m.get_string(2).to_lower().trim_suffix(".")
	var port := int(m.get_string(3))
	if not _is_host(host) or port > 65535 or (m.get_string(3) != "" and port == 0):
		return ["address", none]
	var at_home := is_home(host)
	if scheme == "http" and not at_home:
		return ["https", none]
	var schemes := [scheme]
	# At home many servers send http on to https.
	if scheme != "https":
		schemes = ["http", "https"] if at_home and port != 443 else ["https"]
	# A page of RomM copied from the browser has a path too, so it is also
	# tried without one.
	var paths := [_path(m.get_string(4)), ""] if _path(m.get_string(4)) != "" else [""]
	var out: Array[String] = []
	for s: String in schemes:
		for path: String in paths:
			var usual := port == 0 or port == (80 if s == "http" else 443)
			var one: String = s + "://" + host + ("" if usual else ":%d" % port) + path
			if one.length() <= LONGEST:
				out.append(one)
	return ["address" if out.is_empty() else "", out]


## The part between the scheme and the path, for words on screen and to keep it
## out of reports.
static func host(address: String) -> String:
	return address.get_slice("://", 1).get_slice("/", 0)


## `[host, port, path]`, as Godot wants them.
static func parts(address: String) -> Array:
	var name_ := host(address)
	var port := 80 if is_plain(address) else 443
	if has_port(address):
		port = int(name_.get_slice(":", name_.get_slice_count(":") - 1))
		name_ = name_.left(name_.rfind(":"))
	return [name_.trim_prefix("[").trim_suffix("]"), port, address.substr(address.find("://") + 3 + host(address).length())]


static func has_port(address: String) -> bool:
	return RegEx.create_from_string(":[0-9]+\\z").search(host(address)) != null


static func is_plain(address: String) -> bool:
	return address.begins_with("http://")


## Private networks, the one Tailscale uses, and names only a home network has.
static func is_home(host: String) -> bool:
	if host.begins_with("["):
		return host == "[::1]" or RegEx.create_from_string("^\\[(?:fe[89ab][0-9a-f]|f[cd][0-9a-f]{2}):").search(host) != null
	if not _is_number(host):
		return not host.contains(".") or HOME.any(func(end: String) -> bool: return host.ends_with(end))
	var n := Array(host.split(".")).map(func(part: String) -> int: return int(part))
	return n[0] in [10, 127] or (n[0] == 172 and n[1] in range(16, 32)) or (n[0] == 192 and n[1] == 168) or (n[0] == 169 and n[1] == 254) or (n[0] == 100 and n[1] in range(64, 128))


static func _is_host(host: String) -> bool:
	if host.begins_with("["):
		return host.trim_prefix("[").trim_suffix("]").is_valid_ip_address()
	# "2130706433" and "0x7f.1" are other ways to write a number address. They
	# would pass for a name at home.
	if _is_number(host) or RegEx.create_from_string("(?:^|\\.)(?:[0-9]+|0x[0-9a-f]*)\\z").search(host):
		return _is_number(host)
	return host.length() <= 253 and Array(host.split(".")).all(func(part: String) -> bool: return part != "" and part.length() < 64 and not part.begins_with("-") and not part.ends_with("-"))


static func _is_number(host: String) -> bool:
	const PART := "(?:25[0-5]|2[0-4][0-9]|1[0-9][0-9]|[1-9]?[0-9])"
	return RegEx.create_from_string("^(?:%s\\.){3}%s\\z" % [PART, PART]).search(host) != null


## Only what needs no thought in an address, otherwise nothing.
static func _path(text: String) -> String:
	var parts := text.split("/", false)
	for part in parts:
		if part.begins_with(".") or RegEx.create_from_string("^[A-Za-z0-9._~-]+\\z").search(part) == null:
			return ""
	return "" if parts.is_empty() else "/" + "/".join(parts)
