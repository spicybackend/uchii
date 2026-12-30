class_name SoundSettings
extends SettingsGroup
## Sounds, and where to read again what Uchii said.


func _init(tools: SettingsTools) -> void:
	super(tools)
	id = "sounds"
	name = "Sounds and messages"
	icon = "bell"
	about = "What you hear, and what Uchii tells you."


func rows() -> Array[SettingRow]:
	return [
		SettingRow.toggle("sound", "speaker-high" if Prefs.read("sound/on") else "speaker-slash", "Sounds", Prefs.read("sound/on"), Prefs.flip.bind("sound/on"), "A small sound when you move, choose and go back."),
		SettingRow.page("activity", "pulse", "Activity", _tools.activity_words.call(), func() -> void: _tools.activity.call(), "What needs you, what goes on now and what happened earlier. Nothing is told while you play."),
	]
