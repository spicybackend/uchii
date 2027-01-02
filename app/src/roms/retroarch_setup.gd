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

const STUCK := "Its settings could not be written, and saves could end up in the wrong place. Is the drive full? If not, try again."


## On Windows our quick settings press keys, see InGame. These are RetroArch's
## own at first. It cannot be told there to write a game's save, so it looks
## each second whether there is something new.
const KEYS := {
	"input_save_state": "f2", "input_load_state": "f4", "input_state_slot_decrease": "f6", "input_state_slot_increase": "f7",
	"input_toggle_fast_forward": "space", "input_reset": "h", "input_menu_toggle": "f1", "autosave_interval": "1",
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
	EmulatorFiles.ini(config, {"": _quoted(FIRST)}, {"": _quoted(IN_FLATPAK if s.is_flatpak else own_folders(s.dir) if WindowsEmulators.is_here() else {})})
	# What changes with the game goes in a second file, which counts for more.
	var now := s.dir + "/game.cfg"
	var set_now := Borders.change(config, s.dir, s.border)
	set_now.merge({
		"system_directory": system, "savefile_directory": saves + "/saves", "savestate_directory": saves + "/states", "libretro_directory": s.dir + "/cores",
		# How our quick settings reach it, see InGame.
		"stdin_cmd_enable": "false" if WindowsEmulators.is_here() else "true",
		# It would start with the slot of the game before.
		"state_slot": str(maxi(0, s.slot)),
		# Its log of play time remembers a slot too, and that one would win.
		"content_runtime_log": "false", "content_runtime_log_aggregate": "false",
	})
	if WindowsEmulators.is_here():
		set_now.merge(KEYS)
	# Steam's desktop layout sends Escape for B and Menu, and that ended the game.
	# A key the player chose for it stays.
	if s.pad != "" and EmulatorFiles.values(config, ["input_exit_emulator"]).get("input_exit_emulator", "escape") == "escape":
		set_now["input_exit_emulator"] = "nul"
	if s.keeps:
		set_now.merge(AutoState.OURS)
	if SpeedUp.is_due(s.dir, s.fast if s.hold == "" else {"with": s.hold}):
		set_now.merge(SpeedUp.retroarch(s.fast, s.hold))
	var text := ""
	for key: String in set_now:
		text += "%s = \"%s\"\n" % [key, set_now[key]]
	# Anew, so that nothing of the last game stays. Without this file RetroArch
	# goes by what it kept in the first one, which are the last game's folders.
	if not EmulatorFiles.write(now, text):
		s.problem = STUCK
	var at := PackedStringArray(["--entryslot=%d" % s.slot]) if s.slot >= 0 else PackedStringArray()
	return PackedStringArray(["--config", config, "--appendconfig", now, "--fullscreen"]) + at + PackedStringArray(["-L", s.core, s.rom])


## On Windows it keeps what it writes beside the program, whatever settings it
## is given, and that would mix ours with the player's.
static func own_folders(dir: String) -> Dictionary:
	var at := dir + "/config/retroarch"
	var out := {
		"rgui_config_directory": at + "/config", "input_remapping_directory": at + "/config/remaps", "recording_config_directory": at + "/config/record",
		"playlist_directory": at + "/playlists", "runtime_log_directory": at + "/playlists/logs", "log_dir": at + "/logs",
		"screenshot_directory": at + "/screenshots", "recording_output_directory": at + "/recordings", "thumbnails_directory": at + "/thumbnails", "core_assets_directory": at + "/downloads",
		"content_favorites_path": at + "/playlists/builtin/content_favorites.lpl",
	}
	for kind: String in ["", "image_", "music_", "video_"]:
		out["content_%shistory_path" % kind] = at + "/playlists/builtin/content_%shistory.lpl" % kind
	for key: String in out:
		DirAccess.make_dir_recursive_absolute(out[key].get_base_dir() if key.ends_with("_path") else out[key])
	return out


static func _quoted(values: Dictionary) -> Dictionary:
	var out := {}
	for k: String in values:
		out[k] = "\"%s\"" % values[k]
	return out
