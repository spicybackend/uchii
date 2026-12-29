# Emulators and ROMs: research (29 December 2026)

Nothing here is built yet. Facts were checked on the day; "guess" marks what was not.

## Finding ROMs
- Folder names are close to a standard. ES-DE, EmuDeck and RetroDECK all use `roms/<system>/`, like `snes`, `psx`, `gc`.
- ES-DE's `es_systems.xml` (MIT) lists 195 systems with their folder name, file types and start commands, for Linux and Windows. `es_find_rules.xml` lists where each emulator can be installed. Take our table from these and credit them.
- Look by itself in: `Emulation/roms`, `retrodeck/roms`, `ROMs`, `roms`, in the home folder and on every card or drive. More folders can be added.
- The system comes from the folder first. The extension only decides when it belongs to one system (`.gba`, `.nds`, `.rvz`). `.iso`, `.bin`, `.chd` and `.zip` say nothing by themselves: ask once per folder and remember it.
- Traps: exFAT ignores case, so `roms` and `ROMs` can be one folder; EmuDeck puts `systeminfo.txt` and `metadata.txt` in all of about 170 folders; a `.cue` hides its `.bin` files; an `.m3u` hides its discs; Switch updates and DLC are not games; PS3 and Wii U games can be folders; arcade files need a name list (`sf2.zip`).

## A real card
An EmuDeck layout on exFAT, with the folders of about 170 systems and games in 11 of them, and no emulator installed.

## Starting a game directly
Tried on the PC: RetroArch 1.22.2 with the mGBA core and the homebrew Celeste Classic. A window after 0.4 s, straight into the game, no menu, and it ends on SIGTERM.

Only RetroArch was run. The other commands are from the emulators' own pages (PCSX2, PPSSPP) or from ES-DE (the rest).

| Systems | Emulator | Command |
|---|---|---|
| NES to N64, GB/GBA/DS, Sega, PS1, arcade | RetroArch with one core each | `retroarch -L <core> <rom>` |
| PSP | PPSSPP | `--fullscreen --pause-menu-exit <rom>` |
| PS2 | PCSX2 | `-fullscreen -batch -- <rom>` |
| GameCube, Wii | Dolphin | `-b -e <rom>` |
| Wii U | Cemu | `-f -g <rom>` |
| 3DS | Azahar | `<rom>` |

## Installing
- Linux: Flathub, with `flatpak install --user`, which needs no password; the Flathub remote has to be added for the user first. Windows: winget has RetroArch, PCSX2, PPSSPP, Cemu, Azahar and melonDS; its Dolphin is the old 5.0.
- On the Legion Go a system-wide install asks for an admin password, so it has to be `--user`. No emulator runtime (KDE Platform) is there yet: the first one brings a larger download.
- Sandbox: RetroArch, PPSSPP, Cemu, Azahar and Flycast may read every folder. Dolphin and PCSX2 may not: start them with `flatpak run --filesystem=<rom folder>:ro`. melonDS sees only the home folder.
- RetroArch cores come from buildbot.libretro.com, 268 for Linux and 264 for Windows.
- PS1: use a RetroArch core. DuckStation's author says the Flathub package is an unauthorised copy that should not be trusted, and the licence does not allow sending it preconfigured.
- Switch: do not install or link. Nintendo's DMCA notices of February 2026 named 13 emulators, and asked GitHub to remove what "links to" them. Start one the player installed.
- Never download or point to ROMs, BIOS files, firmware or keys.

## What "instantly" still needs
- A first start without a wizard: we write a small config for each (fullscreen, controller, folders, no first-run questions). Only when there is none yet.
- BIOS: PS2 must have one, some PS1, Saturn, Dreamcast and Neo Geo games too. Check `Emulation/bios` and say what is missing before the game starts.
- A way out: Steam sees the emulator as part of Uchii, so Steam's "Exit game" would close Uchii too (guess). Uchii's in-game quick settings need "Quit game".

## Names and covers
- libretro-thumbnails has box art by No-Intro name, without a key. SteamGridDB can fill gaps with the player's key.
- RetroAchievements knows a game by a hash of the ROM; RetroArch, PCSX2, PPSSPP and Dolphin have it built in (from memory, not checked).

## Instead of our own
- RetroDECK: one Flatpak, all emulators set up, and it starts a game by path (`flatpak run net.retrodeck.retrodeck -s <system> <rom>`). 2.6 GB, Linux only, wants its own folder layout.
- EmuDeck: `ujust get-emudeck` on Bazzite. A desktop wizard, not something to drive from a controller.

## Sources
gitlab.com/es-de/emulationstation-de, flathub.org (API), duckstation.org/install, docs.libretro.com/guides/cli-intro, pcsx2.net/docs/advanced/cli, ppsspp.org/docs/reference/command-line, retrodeck.readthedocs.io, manual.emudeck.com, nintendolife.com (16 February 2026), thejournalpost.com (Switch DMCA), microsoft/winget-pkgs.
