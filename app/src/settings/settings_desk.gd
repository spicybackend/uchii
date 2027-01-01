class_name SettingsDesk
extends RefCounted
## All groups of settings, in the order they show in. main.gd opens the page.

var tools: SettingsTools
var controls: ControlSettings
var help: HelpSettings
var groups: Array[SettingsGroup] = []


func _init(tools_: SettingsTools, buttons: ButtonMap, roms: RomLibrary, rom_menus: RomMenus, romm: RommLibrary, news: NewVersion, reports: Reports, saves: SavesMenus = null, send: SendMenus = null) -> void:
	tools = tools_
	controls = ControlSettings.new(tools, buttons)
	help = HelpSettings.new(tools, news, reports)
	groups = [LookSettings.new(tools), HomeSettings.new(tools), GameSettings.new(tools, romm, saves, send), EmulatedSettings.new(tools, roms, rom_menus), controls, SoundSettings.new(tools), AchievementSettings.new(tools, roms), help]
