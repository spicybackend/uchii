class_name AutoState
## RetroArch's own saving when it ends: it writes a state "auto" after the last
## picture, right before the game's own save, however it is ended. It only loads
## one when Uchii asks for it, see KeptState.

const OURS := {"savestate_auto_save": "true", "savestate_auto_load": "false"}


## A player whose RetroArch went on where it ended, by a choice made in its own
## menu, wants that from Uchii too. Uchii turns that one off at every start.
static func goes_on_by_itself(config: String) -> bool:
	return EmulatorFiles.values(config, ["savestate_auto_load"]).get("savestate_auto_load") == "true"
