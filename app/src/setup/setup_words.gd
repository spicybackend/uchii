class_name SetupWords
## All that the setup says, in one place. Words that other pages have too come
## from those pages.

const STEPS := {"games": "Games", "emulators": "Emulators", "look": "Look", "buttons": "Buttons", "accounts": "Accounts"}
const NEXT := "Next"
const SKIP := "Skip setup"
const LEAVE := "Leave"

# ---- hello

const HELLO := "Welcome to Uchii"
const HELLO_PRESS := "Press the button you use to say yes."
const HELLO_MORE := "On most controllers that is the bottom one. Uchii learns which controller you hold from it, and uses its signs. Or tap one on the screen."
const HELLO_KEYS := "Press Enter to begin."
const HELLO_KEYS_MORE := "A mouse, a finger and a controller work too. Connect a controller at any time, and Uchii shows its buttons."
const LOOKING := "Looking for your games"

# ---- games

const GAMES_SUB := "Turn off what you do not want to see. Your files stay as they are."
const STORES := "On this device"
const ROMS := "Emulated games"
const ADD_FOLDER := "Add a folder"
const ADD_FOLDER_LONG := "Add a folder with ROMs"
const ADD_FOLDER_SUB := "Any folder will do, tidy or not"
const ROMM := "Games on your RomM server"
const ROMM_LONG := "Connect your RomM server"
const ROMM_SUB := "Its games show up here, to download"
const AGAIN := "Look again"
const AGAIN_SUB := "For a card you just put in"
const LEFT_OUT := "Left out"
const WAITS := "Games that wait for an answer"
const NOTHING := "No games yet"
const NOTHING_SUB := "Uchii looked for stores, and for ROM folders on this device and its cards."
const LOOKED := "Where Uchii looked"
const WITHOUT := "Go on without games"
const NO_STORE := "No store is set up here"
const NO_STORE_SUB := "Open one once and sign in. Its games show up by themselves."
const STORE_EMPTY_SUB := "Install one there. It shows up here by itself."

# ---- emulators

const FROM_FLATHUB := "Install from Flathub, free"
const FROM_WINGET := "Install with winget, free"
const BY_HAND := "Install these yourself"
const READY := "Ready to play"
const NOT_NOW := "Not now"
const WHILE := "They download while you go on."
const WHILE_ONE := "It downloads while you go on."
const ALL_HERE := "Every emulator you need is here"
const ALL_HERE_SUB := "Nothing is left to install."
const USED_SUB := "You used it before. Its saves stay where they are."
const USED_OURS := "%s uses Uchii's settings"
const USED_OURS_SUB := "Your own settings and saves stay where they are."
const OWN_NEEDED := "%s needs an emulator of your own"
const OWN_NEEDED_SUB := "Uchii has none to install for %s."
const BIOS_SUB := "From your own console. Choose the folder it is in."

# ---- look

const LOOK := "How should it look?"
const LOOK_SUB := "The whole screen changes as you choose."
const MODES := {"auto": "By time", "light": "Light", "dark": "Dark"}
const ACCENT := "Accent colour"
## By the number of rows on the home screen.
const SIZES := {1: "Large", 2: "Usual size", 3: "Small"}

# ---- buttons

const ONE_BUTTON := "One button to remember"
const TWO_BUTTONS := "Two buttons to remember"
const OPENS := "It opens quick settings: volume, brightness, save, load and close the game."
const OPEN_TOGETHER := "Held together they open quick settings: volume, brightness, save, load and close the game."
const OPENS_HELD := "Held down it opens quick settings: volume, brightness, save, load and close the game."
const OPENS_HERE := "It opens quick settings: volume, brightness, Wi-Fi and what goes on."
const ONE_KEY := "One key to remember"
const OPENS_KEY := "It opens quick settings in Uchii: volume, brightness, Wi-Fi and what goes on."
const NO_BUTTON := "No button for quick settings"
const OPENS_NOT := "Nothing opens them in a game. In Uchii, %s still does."
const TRY := "Press it now to try it. Nothing opens yet."
const TRY_BOTH := "Hold them now to try it. Nothing opens yet."
const TRIED := "That is the one."
## Another one of the four was pressed.
const NOT_IT := "That was %s. This is the one."
const NOT_ANY := "That was %s. None opens quick settings in a game."
const TRIED_BOTH := "That is it."
const CHOOSE_ONE := "Choose a button below if you want one."
## InputPlumber did not take the choice.
const NOT_SET := "Not set yet. It counts as soon as Uchii can set the buttons."
## The button that was pressed belongs to another controller.
const FOR_OTHER := "It has its own button now. The one of your handheld stays."
const THEN := "In games"
const ONLY_HERE := "Here the buttons stay Steam's in games. In Game Mode yours opens quick settings there too."
const HALF_A_SECOND := "For about half a second, in a game."
const CONNECT := "To open them over a game, connect a controller. Its button can be chosen here, or later in Settings > Controls."

# ---- accounts

const ACCOUNTS := "Connect what you use"
const ACCOUNTS_SUB := "All of it can wait. Uchii works without any account."
const SCAN := "Scan it with your phone"
const PASTE := "Paste your keys there. They go straight to this device, over your own Wi-Fi."
const OPEN_TO_SCAN := "Open this part to connect one with your phone."
const FOR := {"steamgriddb": "More covers, banners and logos", "retro": "Your points, and what you unlock in older games", "romm": "Games and saves from your own server"}

# ---- ready

const DONE := "All set"
const TIPS := {
	"menu": ["Uchii's menu", "Arrange your home screen, add widgets, open the settings."],
	"quick": ["Quick settings", "Also over a game, to save, load or close it."],
	"options": ["More for a game", "Its artwork, its place and what starts it."],
}
const QUICK_HERE := "Volume, brightness, Wi-Fi and what goes on."
const QUICK_HELD := "Hold over a game, to save, load or close it."
const LAST := "Before you go"
const GAME_MODE := "Open Uchii when Game Mode starts"
const GAME_MODE_SUB := "Steam starts as usual, and opens Uchii a few seconds later."
const VERSIONS := "Tell me about new versions"
const VERSIONS_SUB := "Asks GitHub once a %s. Uchii never installs one by itself."
const GUIDES := "Guides"
const GUIDES_SUB := "How everything works, on your phone."
const TO_GAMES := "Go to your games"
const TO_HOME := "Go to your home screen"
const INSTALLED := "Your emulators are ready"
const SOME_INSTALLED := "%d of %d emulators are ready"

# ---- once more

const SET_UP_AGAIN := "Set up Uchii again"
const SET_UP_AGAIN_SAYS := "Go through the setup once more, change one part, or start fresh. Nothing changes until you choose something."
const AGAIN_TOP := "This is how it is now. Change one part, or go through all of it."
const ALL_OF_IT := "Go through all of it"
const FRESH := "Start fresh"
const FRESH_ASK := "Start fresh?"
const FRESH_SUB := "Your choices go back to how they were at first, and the setup begins again."
const FRESH_FAILED := "That did not work, and nothing was lost. Try again in a moment."
const KEEP := "Keep everything"
const GOES := "Goes back to how it was at first"
const GOES_ALWAYS := ["Look, controls, sounds and messages", "Always part of it"]
const GOES_TICKED := "Only if you tick it"
const PARTS := {
	"home": ["house-simple", "Home screen", "Widgets, sizes, places and the stores you turned off"],
	"folders": ["folder", "Folders you added", "The files in them stay"],
	"accounts": ["key", "Accounts and keys", "You would have to connect them again, and turn on saves for RomM"],
}
const STAYS := "Always stays"
const STAYS_ALL := [["game-controller", "The files of your games"], ["floppy-disk", "Saves and save states"], ["stack", "Emulators and their settings"], ["image", "Artwork you chose"], ["chart-bar", "Play time"]]


static func games_title(n: int, looking: bool) -> String:
	if n == 0:
		return LOOKING if looking else NOTHING
	return "1 game found" if n == 1 else "%d games found" % n


static func rom_folder(n: int, systems: int) -> String:
	return "No games in it yet" if n == 0 else "%s for %s" % [GameSettings.count(n), "1 system" if systems == 1 else "%d systems" % systems]


static func missing(n: int) -> String:
	return "1 emulator is missing" if n == 1 else "%d emulators are missing" % n


static func missing_sub(ready: int, n: int, games: int) -> String:
	# Needed, not enough: some want a BIOS file too, which has a row of its own.
	var need := "%s %s" % ["needs" if games == 1 else "need", "this one" if n == 1 else "these"]
	if ready == 0:
		return "%s %s." % ["1 game" if games == 1 else "%d games" % games, need]
	return "%d of your emulated games %s ready. %d more %s." % [ready, "is" if ready == 1 else "are", games, need]


static func install(n: int, go_on: bool) -> String:
	return "Install %d%s" % [n, " and go on" if go_on else ""]


static func for_systems(systems: Array, games: int) -> String:
	var names := systems.slice(0, 2).map(func(id: String) -> String: return RomSystems.name_of(id))
	return "%s%s, %s" % [" and ".join(names), " and more" if systems.size() > 2 else "", GameSettings.count(games)]


static func bios(system: String, also: bool) -> String:
	return "%s %sneeds a BIOS file" % [RomSystems.name_of(system), "also " if also else ""]


static func ready_sub(n: int, looking: bool) -> String:
	if n == 0:
		return LOOKING + ". They show up by themselves." if looking else "Games show up on your home screen by themselves."
	return "1 game is on your home screen." if n == 1 else "%d games are on your home screen." % n


## The first letter small, for the middle of a sentence. Names keep theirs.
static func inside(text: String) -> String:
	return text.left(1).to_lower() + text.substr(1) if text.begins_with("The ") else text


static func listed(names: Array) -> String:
	return names[0] if names.size() == 1 else ", ".join(names.slice(0, -1)) + " and " + names[-1]


# ---- how each part is now


static func now(part: String, desk: SetupDesk) -> String:
	match part:
		"games": return _games_now(desk)
		"emulators": return _emulators_now(desk)
		"look":
			var words: Array[String] = []
			if Themes.has_modes():
				words.append(MODES[Themes.read("mode")])
			if Themes.ALL[Themes.current()].accent:
				words.append(Themes.accent_name())
			return ", ".join(words)
		"buttons": return ButtonsPart.in_words(desk)
	var all := Accounts.SERVICES.keys().filter(func(s: String) -> bool: return Accounts.has(s)).map(func(s: String) -> String: return Accounts.SERVICES[s].name)
	return "None connected" if all.is_empty() else listed(all)


static func _games_now(desk: SetupDesk) -> String:
	var from: Array = desk.tools.sources.call().keys().filter(func(s: String) -> bool: return not GameLibrary.is_hidden(s)).map(func(s: String) -> String: return GameLibrary.SOURCES[s])
	if not desk.roms.roms.is_empty():
		from.append("your folders")
	return NOTHING if desk.count() == 0 else "%d from %s" % [desk.count(), listed(from)]


static func _emulators_now(desk: SetupDesk) -> String:
	var missing_ := EmulatorNeeds.missing(desk.roms).size()
	var bios_ := EmulatorNeeds.bios(desk.roms).size()
	var here := desk.roms.installed.size()
	if missing_ > 0:
		return "%d here, %d missing" % [here, missing_]
	if bios_ > 0:
		return "%d here, a BIOS file is missing" % here
	return "%d here, none missing" % here
