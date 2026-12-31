class_name SoundSettings
extends SettingsGroup
## Sounds, which messages appear, and where to read them again.


func _init(tools: SettingsTools) -> void:
	super(tools)
	id = "sounds"
	name = "Sounds and messages"
	icon = "bell"
	about = "What you hear, and what Uchii tells you."


func rows() -> Array[SettingRow]:
	var out: Array[SettingRow] = [
		SettingRow.toggle("sound", "speaker-high" if Prefs.read("sound/on") else "speaker-slash", "Sounds", Prefs.read("sound/on"), Prefs.flip.bind("sound/on"), "A small sound when you move, choose and go back."),
		SettingRow.page("activity", "pulse", "Activity", _tools.activity_words.call(), func() -> void: _tools.activity.call(), "What needs you, what goes on now and what happened earlier. Nothing is told while you play."),
		SettingRow.head("Which messages appear"),
	]
	out.append_array(MessageKinds.rows())
	out.append(SettingRow.toggle("ring", "circle", "Ring while Uchii works by itself", Prefs.read(MessageKinds.RING), Prefs.flip.bind(MessageKinds.RING), "The small ring beside the time, such as for covers. What you started yourself still says how far it is."))
	return out
