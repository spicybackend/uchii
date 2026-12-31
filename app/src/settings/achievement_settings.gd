class_name AchievementSettings
extends SettingsGroup
## RetroAchievements in the emulators: what shows over a game, and whether each
## one is signed in. Their settings files are read on a worker.

const NAMES := ["As it is", "Show", "Hide"]
const FOR_SOUND := ["As it is", "On", "Off"]
const PARTS := {
	AchievementPopups.UNLOCKED: ["trophy", "Unlocked achievements", "The pop-up when you unlock one."],
	AchievementPopups.PROGRESS: ["gauge", "Progress and challenges", "How far you are, and a sign while a challenge goes on."],
	AchievementPopups.BOARDS: ["chart-bar", "Leaderboards", "When a score or time starts to count, and how it went."],
	AchievementPopups.SOUND: ["speaker-high", "Sound", "The sound when you unlock one."],
}
const HOW := " “As it is” leaves each emulator the way it is set up. Counts from the next game you start."
## These were searched for it at their released versions, see NOTES.md.
const WITHOUT := ["azahar", "cemu", "melonds"]
## Not looked at again within this time, in milliseconds.
const FRESH := 2000

var _library: RomLibrary
## `{ id: { ours, in, on, hardcore, now } }` of the emulators that are here.
var _facts := {}
var _looked := -FRESH
var _looking := false


func _init(tools: SettingsTools, library: RomLibrary) -> void:
	super(tools)
	_library = library
	id = "achievements"
	name = "Achievements"
	icon = "trophy"
	about = "RetroAchievements in your emulated games. Steam shows the achievements of its own games by itself, and Uchii cannot change that."


# ---- what is known


func _look() -> void:
	if _looking or Time.get_ticks_msec() - _looked < FRESH:
		return
	_looking = true
	WorkerThreadPool.add_task(_gather.bind(get_instance_id(), _library.installed.keys()))


static func _gather(me: int, ids: Array) -> void:
	_hand_over.call_deferred(me, facts_of(ids))


static func _hand_over(me: int, facts: Dictionary) -> void:
	var s := instance_from_id(me) as AchievementSettings
	if s:
		s._looking = false
		s._looked = Time.get_ticks_msec()
		if s._facts != facts:
			s._facts = facts
			s._tools.refresh.call()


static func facts_of(ids: Array) -> Dictionary:
	var out := {}
	for one: String in AchievementPopups.KEYS:
		if one not in ids:
			continue
		if not Emulators.uses_ours(one):
			out[one] = {"ours": false}
			continue
		var dir := ProjectSettings.globalize_path("user://emulators/" + one)
		out[one] = AchievementLogin.look(one, dir)
		out[one].merge({"ours": true, "now": {}})
		for part: String in PARTS:
			out[one].now[part] = AchievementPopups.now(one, dir, part)
	return out


# ---- the rows


func rows() -> Array[SettingRow]:
	_look()
	var out: Array[SettingRow] = []
	var ours := _facts.keys().filter(func(one: String) -> bool: return _facts[one].ours)
	if not ours.is_empty():
		out.append(SettingRow.head("Achievements in games"))
		for part: String in PARTS:
			out.append(_part(part, ours))
	if not _facts.is_empty():
		out.append(SettingRow.head("Is it set up?"))
	for one: String in _facts:
		out.append(_emulator(one))
	var without := WITHOUT.filter(func(one: String) -> bool: return _library.installed.has(one))
	if not without.is_empty():
		out.append(SettingRow.fact("without", "x-circle", _list(without), "No achievements", "RetroAchievements does not work in %s." % _list(without)))
	if _facts.is_empty() and without.is_empty():
		out.append(SettingRow.fact("none", "stack", "No emulator for them yet", "", "RetroArch, PCSX2, PPSSPP and Dolphin can unlock achievements. Install one under “Emulated games”."))
	out.append(SettingRow.head("In Uchii"))
	out.append(SettingRow.page("key", "medal", "Say what I unlocked after a game", "Connected" if Accounts.has("retro") else "Needs your key", func() -> void: _tools.accounts.call("retro"), "With your RetroAchievements web API key. It can only read: unlocking happens in the emulator, once that is signed in."))
	return out


static func _list(ids: Array) -> String:
	var names := ids.map(func(one: String) -> String: return Emulators.ALL[one].name)
	return names[0] if names.size() == 1 else "%s and %s" % [", ".join(names.slice(0, -1)), names[-1]]


func _part(part: String, ours: Array) -> SettingRow:
	var with := ours.filter(func(one: String) -> bool: return AchievementPopups.KEYS[one].has(part))
	var without := ours.filter(func(one: String) -> bool: return one not in with)
	var look: Array = PARTS[part]
	if with.is_empty():
		return SettingRow.fact(part, look[0], look[1], "Always shown", "%s has no setting for this." % _list(without))
	var choice := AchievementPopups.chosen(part)
	var says: String = look[2] + HOW
	if not without.is_empty():
		says += " %s always shows it." % _list(without)
	var r := SettingRow.choice(part, look[0], look[1], FOR_SOUND if part == AchievementPopups.SOUND else NAMES, AchievementPopups.CHOICES.find(choice), func(to: int) -> void:
		if to == 0:
			Prefs.remove(part)
		else:
			Prefs.write(part, AchievementPopups.CHOICES[to])
	, says)
	r.below = "In " + _list(with) if choice != AchievementPopups.AS_IT_IS else _now(part, with)
	return r


## "Set to show in RetroArch and PCSX2, not in PPSSPP". Not "on": it may not be
## signed in yet, and then nothing shows.
func _now(part: String, ids: Array) -> String:
	var out := []
	for pair: Array in [["on", "set to %s in " % ("play" if part == AchievementPopups.SOUND else "show")], ["partly", "some of it in "], ["off", "not in "]]:
		var some := ids.filter(func(one: String) -> bool: return _facts[one].now[part] == pair[0])
		if not some.is_empty():
			out.append(pair[1] + _list(some))
	var words := ", ".join(out)
	return words.left(1).to_upper() + words.substr(1)


func _emulator(one: String) -> SettingRow:
	var f: Dictionary = _facts[one]
	var name_ := Emulators.name_of(one)
	if not f.ours:
		return SettingRow.fact(one, "stack", name_, "Uses your own settings", "Uchii does not look at those or change them. Sign in and choose the pop-ups in %s itself." % name_)
	var r := SettingRow.page(one, "stack", name_, "Signed in" if f.in else "Not signed in", func() -> void: _tools.open.call(PaperPage.new("Achievements in " + name_, AchievementLogin.page(one, _facts[one], _library.installed))), "Shows how to %s, step by step." % ("change it" if f.in else "sign in"))
	if f.in and not f.on:
		r.below = "Achievements are turned off in it"
	elif f.hardcore:
		r.below = AchievementLogin.hardcore_words(one)
	return r
