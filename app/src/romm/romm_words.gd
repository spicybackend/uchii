class_name RommWords
## What Uchii says about connecting to a RomM server, on its own screen and on
## the phone. The names are those of RommApi and RommPair.

const SHORT := {
	"": "Not set up", "checking": "Checking", "looking": "Looking for it", "waiting": "Waiting for you", "ok": "Connected",
	"address": "Not an address", "https": "Needs https", "offline": "Could not be reached", "unsafe": "Not trusted",
	"moved": "Leads elsewhere", "gate": "Asks for a sign-in", "refused": "Connect it again", "busy": "Busy, try again soon",
	"old": "Please update RomM", "other": "No RomM there", "broken": "Odd answer", "denied": "Not approved",
	"expired": "Took too long", "rights": "Needs more rights", "left": "Removed", "left_here": "Removed",
	"unsaved": "Could not be saved",
}
const LONG := {
	"": "Scan the code with your phone and enter the address of your RomM server. You approve Uchii there, so it never sees your password.",
	"looking": "Uchii looks for your server. This can take a moment.",
	"waiting": "Now approve Uchii on your server: with the button on your phone, or scan this code.",
	"ok": "Uchii can see the games on your server. It may only look at them and fetch them, not change them.",
	"address": "That is not an address Uchii can use. Enter the one you open RomM with in your browser.",
	"https": "For a server outside your home the address has to start with https. Otherwise others on the way could read along.",
	"offline": "Your server does not answer. Is it on, and is this device on the same network?",
	"unsafe": "This device does not trust the certificate of your server. Add it to the system, or use the address at home.",
	"moved": "This address leads to another one. Connect again with the one your browser shows in the end.",
	"gate": "Something in front of your server wants a sign-in of its own. Let Uchii through to /api and /assets, or use the address at home.",
	"refused": "Your server does not accept Uchii any more. Scan the code and connect it again.",
	"busy": "Your server was asked too often. Wait a minute, then try again.",
	"old": "Uchii needs RomM 5.0 or newer. Update your server, then try again.",
	"other": "Something answers at this address, but it is not RomM. Check the address and the number after the colon.",
	"broken": "Your server gave an answer Uchii does not understand. Try again, or update RomM.",
	"denied": "It was not approved on your server. Try again if that was a mistake.",
	"expired": "It was not approved within ten minutes. Try again.",
	"rights": "Uchii needs the rights to see your systems and your games. Try again and leave both on.",
	"unsaved": "Uchii could not save its key on this device, so nothing has changed. Try again in a moment.",
	"left": "Uchii forgot your server, and its key no longer works there.",
	"left_here": "Uchii forgot your server. To end its key there too, delete \"Uchii\" in RomM under Client API Tokens.",
}
const OK_SAVES := "Uchii can see the games on your server and keep your saves there. It cannot change your games."
const OK_SEND := "Uchii can see the games on your server and add yours when you send them. It never changes or removes one there."
const SAVES_AGAIN := "To keep saves there, connect your server once more: its key may only read games so far. Scan the code and approve Uchii again."
const AWAY := "It is on your server, not on this device yet."
const NOT_FOR_US := "Uchii cannot play this kind of file, so there is no use in fetching it."
const PLAIN := "Your server uses http, so others on your home network could read along."
const PRIVATE := "Its address and key stay on this device. The page closes when you leave this screen."


## What came of it: the games on the server, and what is left out.
static func found(l: RommLibrary) -> String:
	var no: Dictionary = l.left_out()
	if l.count() + no.games + no.names == 0:
		return OK_SEND if Accounts.read("romm", "send") == "yes" else OK_SAVES if Accounts.read("romm", "saves") == "yes" else LONG.ok
	var out := "Uchii found %s on your server." % _some(l.count(), "game")
	if l.count_here() > 0:
		out += " %d of them %s on this device too." % [l.count_here(), "is" if l.count_here() == 1 else "are"]
	if no.systems > 0:
		out += " %s there %s not in Uchii yet." % [_some(no.systems, "system"), "is" if no.systems == 1 else "are"]
	if no.names > 0:
		out += " %s a name it cannot use." % ("1 more game has" if no.names == 1 else "%d more games have" % no.names)
	return out


static func _some(n: int, what: String) -> String:
	return "%d %s%s" % [n, what, "" if n == 1 else "s"]


## A name that fits in the status pill.
static func title(g: Game) -> String:
	var out := g.plain_title()
	return out if out.length() <= 28 else out.left(27).strip_edges() + "…"


## "A, B and 798 more." Short, as the reason stands before it.
static func names(some: Array) -> String:
	var first := some.slice(0, 2).map(func(n: String) -> String: return n if n.length() <= 20 else n.left(19).strip_edges() + "…")
	return ", ".join(first) + (" and %d more." % (some.size() - 2) if some.size() > 2 else ".")


## 0.4 MB is "400 KB", as shops and drives count.
static func size(bytes: int) -> String:
	if bytes < 1000000:
		return "%d KB" % maxi(1, roundi(bytes / 1e3))
	if bytes < 1000000000:
		return ("%.1f MB" if bytes < 10000000 else "%.0f MB") % (bytes / 1e6)
	return "%.1f GB" % (bytes / 1e9)


static func short(state: String) -> String:
	return SHORT.get(state, SHORT.broken)


static func long(state: String) -> String:
	return LONG.get(state, "")
