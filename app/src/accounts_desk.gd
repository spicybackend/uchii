class_name AccountsDesk
extends Node
## The work behind the accounts, for every page that shows them: the page for
## the phone, the code of a RomM server, and whether each service took its key.
## All of it ends when this leaves the tree.

## Something to show differs.
signal changed
## The phone sent something for this service.
signal came(service: String)
## A key that the player just gave was accepted, or one was removed. Never for one
## that was there and is only checked: what hears of this starts over.
signal account_changed(service: String)
## How a service took its key.
signal checked(service: String, how: String)

const SAYS := {
	"": "Not set up", "checking": "Checking", "ok": "Connected",
	"refused": "Key not accepted", "offline": "Could not be reached", "unsaved": "Could not be saved",
}
const NO_WIFI := "Connect to Wi-Fi first, then open this screen again."

var link := PhoneLink.new()
var pair: RommPair
## See SAYS, and RommWords for RomM.
var state := {}

var _romm: RommLibrary
var _check: Dictionary
## `{ service: true }` of keys that nobody heard of yet: they were saved, but
## the service could not be reached. Also once this page is closed.
static var _untold := {}


## `check`: for each service, a function that calls back with how it went.
func _init(check: Dictionary, romm: RommLibrary) -> void:
	_check = check
	_romm = romm
	pair = RommPair.new(romm.api)
	for id: String in Accounts.SERVICES:
		state[id] = ""
	link.pages["romm"] = func() -> Array: return RommPhone.page(pair, link.form_of("romm", {"address": pair.typed}))
	link.got.connect(func(service: String, values: Dictionary) -> void:
		came.emit(service)
		if service == "romm":
			pair.start(values.get("address", ""))
			return
		if not Accounts.write(service, values):
			state[service] = "unsaved"
			changed.emit()
			return
		_untold[service] = true
		attempt(service))
	pair.changed.connect(func() -> void:
		state.romm = pair.state
		changed.emit())
	pair.paired.connect(func() -> void: account_changed.emit("romm"))
	add_child(link)
	add_child(pair)


## Opens the page for the phone, and asks about the keys there are.
func start() -> void:
	link.start()
	for id: String in Accounts.SERVICES:
		if Accounts.has(id):
			attempt(id)


func attempt(service: String) -> void:
	state[service] = "checking"
	changed.emit()
	_check[service].call(func(how: String) -> void:
		if not is_instance_valid(self) or state[service] != "checking":
			return
		state[service] = how
		changed.emit()
		checked.emit(service, how)
		if how == "ok" and _untold.erase(service):
			account_changed.emit(service))


## A page that is left takes no key any more, whatever the server says now.
func _exit_tree() -> void:
	pair.leave()


func is_pairing(service: String) -> bool:
	return service == "romm" and pair.is_busy()


## What to scan now, "" without a network.
func code() -> String:
	return pair.link if pair.state == "waiting" else link.url


## How a service is doing, in a few words.
func short(service: String) -> String:
	return RommWords.short("rights" if wants_more() != "" else state[service]) if service == "romm" else SAYS[state[service]]


## What the player has to know about RomM now, beside how to begin, or "".
func says() -> String:
	return RommWords.long(state.romm) if state.romm not in ["", "ok", "checking"] else wants_more()


## The key is good for games, but the player wants to keep saves there too, or
## to send games: what to say about that, or "". A key that was asked for and
## refused by the server is not worth another try.
func wants_more() -> String:
	if not Accounts.has("romm") or state.romm not in ["ok", "checking", ""]:
		return ""
	if Prefs.read(RommSaves.KEEP) and Accounts.read("romm", "saves") != "yes":
		return RommWords.SAVES_AGAIN
	return SendMenus.AGAIN if Prefs.read(RommSend.SEND) and Accounts.read("romm", "send") == "" else ""


# ---- what the player can do about one


## For the footer, without the way out.
func hints(service: String) -> Array:
	if is_pairing(service):
		return [["options", "Stop"]]
	if Accounts.has(service):
		return [["options", "Remove" if service == "romm" else "Remove key"], ["accept", "Check again"]]
	return [["accept", "Try again"]] if service == "romm" and pair.can_repeat() else []


## True when that did something the footer has to follow.
func press(service: String, action: String) -> bool:
	if action == "accept":
		if is_pairing(service):
			return false
		if Accounts.has(service):
			attempt(service)
		elif service == "romm" and pair.can_repeat():
			pair.repeat()
		return false
	if is_pairing(service):
		pair.stop()
	elif not Accounts.has(service):
		return false
	elif service == "romm":
		pair.forget()
		account_changed.emit("romm")
	else:
		Accounts.forget(service)
		_untold.erase(service)
		state[service] = ""
		changed.emit()
		account_changed.emit(service)
	return true
