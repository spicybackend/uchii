class_name RetroArchSetup
## Uchii's settings for RetroArch, and its cores.

const CORES := "https://buildbot.libretro.com/nightly/%s/x86_64/latest/"
## Where RetroArch or the system keep cores, besides our own folder.
const CORE_FOLDERS: Array[String] = ["/usr/lib/libretro", "/usr/lib64/libretro", "/usr/lib/x86_64-linux-gnu/libretro"]
## In the Flatpak these are part of the app.
const IN_FLATPAK := {
	"assets_directory": "/app/share/libretro/assets/", "content_database_path": "/app/share/libretro/database/rdb", "libretro_info_path": "/app/share/libretro/info",
	"joypad_autoconfig_dir": "/app/share/libretro/autoconfig", "video_filter_dir": "/app/lib/retroarch/filters/video", "audio_filter_dir": "/app/lib/retroarch/filters/audio",
	"video_shader_dir": "/app/share/libretro/shaders", "overlay_directory": "/app/share/libretro/overlays",
}
const FIRST := {
	"video_fullscreen": "true", "video_windowed_fullscreen": "true", "config_save_on_exit": "true",
	# So little is lost when the battery runs out.
	"autosave_interval": "20", "quit_press_twice": "false", "check_firmware_before_loading": "false", "discord_allow": "false",
	# Both sticks pressed open its menu.
	"input_menu_toggle_gamepad_combo": "2",
	"sort_savefiles_enable": "false", "sort_savestates_enable": "false", "sort_savefiles_by_content_enable": "false", "sort_savestates_by_content_enable": "false",
	"savefiles_in_content_dir": "false", "savestates_in_content_dir": "false", "systemfiles_in_content_dir": "false",
}


static func core_file(core: String) -> String:
	return core + ("_libretro.dll" if WindowsEmulators.is_here() else "_libretro.so")


## The core if it is on this computer, or "". `box`: RetroArch is a Flatpak,
## which does not see the system's own cores.
static func find_core(core: String, box: bool) -> String:
	var folders: Array[String] = [ProjectSettings.globalize_path("user://emulators/retroarch/cores")]
	# One the player fetched in RetroArch itself is as good.
	if WindowsEmulators.is_here():
		folders.append(WindowsEmulators.find("retroarch").get_base_dir() + "/cores")
	else:
		folders.append(Emulators.own_folder("retroarch", "config") + "/retroarch/cores")
	if not box:
		folders.append_array(CORE_FOLDERS)
	for dir in folders:
		if FileAccess.file_exists(dir + "/" + core_file(core)):
			return dir + "/" + core_file(core)
	return ""


static func arguments(s: EmulatorSetup.Start) -> PackedStringArray:
	var system := s.dir + "/system"
	var saves := s.saves + "/" + s.game.system
	for f: String in [saves + "/saves", saves + "/states"]:
		DirAccess.make_dir_recursive_absolute(f)
	# Flycast keeps memory cards beside its BIOS.
	EmulatorFiles.lead(system + "/dc", s.saves + "/dreamcast/dc")
	Bios.link(["psx", "saturn", "segacd", "dreamcast", "nes", "gb", "gbc", "gba", "neogeo"], s.known, s.bios, system)
	var config := s.dir + "/config/retroarch/retroarch.cfg"
	EmulatorFiles.ini(config, {"": _quoted(FIRST)}, {"": _quoted(IN_FLATPAK if s.is_flatpak else {})})
	# What changes with the game goes in a second file, which counts for more.
	var now := s.dir + "/game.cfg"
	EmulatorFiles.write(now, "")
	var set_now := Borders.change(config, s.dir, s.border)
	set_now.merge({
		"system_directory": system, "savefile_directory": saves + "/saves", "savestate_directory": saves + "/states", "libretro_directory": s.dir + "/cores",
		# How our quick settings reach it, see InGame.
		"stdin_cmd_enable": "false" if WindowsEmulators.is_here() else "true",
		# It would start with the slot of the game before.
		"state_slot": str(maxi(0, s.slot)),
	})
	if SpeedUp.is_due(s.dir, s.fast):
		set_now.merge(SpeedUp.retroarch(s.fast))
	EmulatorFiles.ini(now, {}, {"": _quoted(set_now)})
	var at := PackedStringArray(["--entryslot=%d" % s.slot]) if s.slot >= 0 else PackedStringArray()
	return PackedStringArray(["--config", config, "--appendconfig", now, "--fullscreen"]) + at + PackedStringArray(["-L", s.core, s.rom])


static func _quoted(values: Dictionary) -> Dictionary:
	var out := {}
	for k: String in values:
		out[k] = "\"%s\"" % values[k]
	return out
