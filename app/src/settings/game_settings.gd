class_name GameSettings
extends SettingsGroup
## Where games come from, each store on or off, and the accounts. A new source
## or service is one more row in here.

const ICONS := {"steam": "steam-logo", "epic": "rocket-launch", "heroic": "shield", "xbox": "game-controller"}

var _romm: RommLibrary
var _saves: SavesMenus
var _send: SendMenus


func _init(tools: SettingsTools, romm: RommLibrary, saves: SavesMenus = null, send: SendMenus = null) -> void:
	super(tools)
	_romm = romm
	_saves = saves
	_send = send
	id = "games"
	name = "Games and accounts"
	icon = "storefront"
	about = "Where your games come from, and the accounts Uchii may use."


func needs() -> int:
	return Trouble.REFUSED.keys().filter(Accounts.is_refused).size() + (_saves_rows().filter(func(r: SettingRow) -> bool: return r.needs > 0).size())


## Saves on the server, and games sent there.
func _saves_rows() -> Array[SettingRow]:
	var out: Array[SettingRow] = []
	if _saves:
		out.append_array(_saves.rows())
	if _send:
		out.append_array(_send.rows())
	return out


func rows() -> Array[SettingRow]:
	var scan := SettingRow.action("scan", "arrows-clockwise", "Look for games again", "", func() -> void: _tools.look_for_games.call(), "Uchii also looks by itself, when it opens and when you come back to it.")
	if _tools.is_looking.call():
		scan.value = "Looking now"
		scan.act = Callable()
	var out: Array[SettingRow] = [SettingRow.head("Your games"), scan]
	var found: Dictionary = _tools.sources.call()
	for source: String in GameLibrary.SOURCES:
		# The Xbox app is on Windows only: no use to tell others to open it.
		if source == "xbox" and not found.has(source) and OS.get_name() != "Windows":
			continue
		out.append(_source(source, found.get(source, -1)))
	out.append(SettingRow.page("mine", "list", "Your store games", count(_tools.store_games.call()), func() -> void: _tools.lists.call("stores"), "All of them in a list, with their artwork, play time and achievements."))
	out.append(_romm_row())
	if Accounts.has("romm"):
		out.append(SettingRow.page("there", "list", "Games on your server", "%d of %d here" % [_romm.count_here(), _romm.count()] if _romm.count() > 0 else "", func() -> void: _tools.lists.call("server"), "All of them in a list, to look through and download."))
	out.append_array(_saves_rows())
	out.append(SettingRow.head("Accounts"))
	for service: String in ["steamgriddb", "retro"]:
		out.append(_account(service, AccountsLayer.SAYS["ok" if Accounts.has(service) else ""]))
	return out


## `n`: how many games it has here, below 0 when it is not here itself.
func _source(source: String, n: int) -> SettingRow:
	var name_: String = GameLibrary.SOURCES[source]
	if n < 0:
		return SettingRow.fact(source, ICONS[source], name_, "Not found", "%s is not on this device, or was never opened. Open it once and sign in, then look for games again." % name_)
	var is_on := not GameLibrary.is_hidden(source)
	var r := SettingRow.toggle(source, ICONS[source], name_, is_on, func() -> void:
		GameLibrary.hide(source, is_on)
		_tools.sources_changed.call()
	, "Its games are on the home screen and in search. Turn it off to hide them; they keep their places." if is_on else "Its games are hidden. Turn it on, and they are back in the same places.")
	r.value = count(n)
	return r


static func count(n: int) -> String:
	return "No games" if n == 0 else "1 game" if n == 1 else "%d games" % n


func _romm_row() -> SettingRow:
	var state := _romm.state
	var is_fine := state in ["", "ok", "stopped"]
	var r := _account("romm", RommWords.short("" if not Accounts.has("romm") else "ok" if is_fine else state))
	if Accounts.has("romm") and not Accounts.is_refused("romm"):
		if is_fine and _romm.count() > 0:
			r.value = count(_romm.count())
		elif not is_fine:
			r.says = RommWords.long(state)
	return r


func _account(service: String, value: String) -> SettingRow:
	var s: Dictionary = Accounts.SERVICES[service]
	var r := SettingRow.page(service, s.icon, s.name, value, func() -> void: _tools.accounts.call(service), s["for"] + ".")
	if Accounts.is_refused(service):
		r.value = AccountsLayer.SAYS["refused"] if service != "romm" else RommWords.short("refused")
		r.needs = 1
		r.mark = "!"
		r.says = Trouble.REFUSED[service][1] + "."
	return r
