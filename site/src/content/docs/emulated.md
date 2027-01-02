---
title: Emulated games
description: Play your ROMs from the home screen. Uchii finds them, installs an emulator and starts the game.
order: 5
---

Uchii finds your ROMs, gives each system a tile on the home screen, and starts a game straight away in its emulator, full screen and with your controller.

<p class="callout note">Emulated games on Windows are new, and tried in a virtual machine only. Uchii brings no games and no BIOS files: use copies of what you own.</p>

## Quick start

1. Put your ROMs in `~/Emulation/roms` or `~/ROMs`, ideally in a folder for each system. The same folders on a card or drive work too.
2. Open a system's tile on the home screen. If it says **Needs an emulator** and Flatpak is on your device (it is on SteamOS and Bazzite), press the menu button and choose **Install**. It needs no password. On Windows, Windows itself may ask you first. Without Flatpak, install one yourself and add it, as in [Emulators](#emulators).
3. If it says **Needs a BIOS file**, add the folder yours is in.
4. Pick a game.

Everything else is in **Menu > Settings > Emulated games**.

## Where Uchii looks

Uchii looks in these folders, in your home folder and on every card and drive:

- `Emulation/roms`, as EmuDeck makes it
- `retrodeck/roms`
- `ROMs`

Do you use another program already? Uchii also takes the folder that EmuDeck, RetroDECK or ES-DE has in its own settings, wherever it is, and on Windows `RetroBat\roms` in your home folder and on every drive. It only reads those settings. A whole drive or your whole home folder does not count: add a folder on it instead.

Yours are somewhere else? Add any folder in **Settings > Emulated games > ROM folders**. Uchii never changes or deletes the files you put there. A folder it found by itself can be taken off the list there too, and stays off.

Uchii tells the system from the folder's name first (`snes`, `Super Nintendo` and `sfc` all work), then from the type of file, then from a look inside. If that is not enough, Uchii asks once for the whole folder, under **Which system are these for?** To change what you said, or to say that they are not games, open **Settings > Emulated games > Your answers about folders**.

Each system with games gets a tile that opens a page with all of them. Search finds them too, and **More > Put on the home screen** gives one game a tile of its own. Games you add show up when you come back to Uchii. If one does not, choose **Settings > Games and accounts > Look for games again**.

Your games are on a server at home? Uchii shows and downloads them from [your own RomM server](/docs/romm/).

## Emulators

| System | Emulator |
|---|---|
| NES, SNES, Nintendo 64, Game Boy, Game Boy Color, Game Boy Advance | RetroArch |
| Nintendo DS | melonDS |
| Nintendo 3DS | RetroArch, or Azahar |
| GameCube, Wii | Dolphin |
| Wii U | Cemu |
| PlayStation, Saturn, Dreamcast, Neo Geo, arcade | RetroArch |
| PlayStation 2 | PCSX2 |
| PlayStation Portable | PPSSPP |
| Master System, Game Gear, Mega Drive, 32X, Mega CD | RetroArch |

RetroArch plays each system with a part of its own, called a core. Uchii fetches the core when you start the first game of a system, which needs internet once.

### Let Uchii install one

Open **Settings > Emulated games > Emulators**, pick one and choose **Install**, or install it from a system's page with **Y**. You see how large it is and how far it is, and can stop it. It needs no password and goes on while you do something else.

### Use one you have

Uchii finds the emulators above by itself, whether they are Flatpaks, programs from your distribution, or AppImages in `~/Applications`, `~/AppImages` or `~/.local/bin`.

On Windows it finds them where their installers put them, and unpacked in your home folder or a folder called `Emulators`. Two things differ there:

- Uchii cannot install Dolphin. Get it from [dolphin-emu.org](https://dolphin-emu.org/download/) and unpack it in your home folder.
- Azahar, Cemu and melonDS always start with your own settings. Open each once by itself to set up your controller.

Each emulator has a **Settings** row. With **Uchii's**, full screen, the controller and BIOS files are set up for you. With **Your own**, it starts as you set it up, with its own saves. Uchii never changes your own settings, and an emulator you used before starts with yours.

### Add your own, or pick another

- **An emulator Uchii does not know:** install it yourself, then add it in **Settings > Emulated games > Emulators > Add your own** and say which system it is for. If games do not start, change its **Command**, where `{game}` stands for the game.
- **One game:** choose **More** on it, then **Start with**.
- **A whole system:** **Settings > Emulated games > Systems**, then **Games start with**.

Saves of one emulator may not work in another.

## All your games in a list

**Settings > Emulated games > Your games** lists every ROM by system, with its size, play time and cover. Choose a game to see its file, the emulator that starts it and where its cover is from.

- Search in it, or show only the games with **No cover**, with achievements, or that you **Never played**.
- **All of these** does something for every game in the list now. **Find missing covers** also asks again for games that had none before. **Fetch covers again** gets new ones for those Uchii found by itself. A picture you chose stays, and without internet nothing is lost.
- With a [RetroAchievements key](/docs/accounts/), it shows how many achievements each game has. Uchii goes by the name and does not check the file, so your version may be one that RetroAchievements does not know.

Your store games have the same list, in **Settings > Games and accounts > Your store games**.

## BIOS files

Some systems need one: PlayStation 2 always, Mega CD one for each region, and PlayStation, Saturn, Dreamcast, Neo Geo and arcade for some games.

Put them in any folder, under any name: Uchii knows a BIOS file by what is in it. It looks in `Emulation/bios` and `retrodeck/bios` by itself, in the BIOS folder that EmuDeck or RetroDECK has in its settings, and in a folder named `bios` beside each ROM folder. Add another folder in **Settings > Emulated games > BIOS folders**.

A system's page says what is still missing. A file that Uchii does not find is damaged, changed or not on its list.

## Saves

With Uchii's settings, saves are in `~/.local/share/uchii/saves`, or `%APPDATA%\uchii\saves` on Windows, in one folder for each system. They stay when you remove a game or an emulator. Before you remove Uchii itself, see [how to keep them](/docs/update-remove/#remove).

Saves from another setup, such as EmuDeck, are not brought over. To keep using them, set that emulator to **Your own** settings.

## While you play

- **Save where you are**, go back to it, or speed the game up: see [Playing emulated games](/docs/emulated-play/).
- **Close game** in the [quick settings](/docs/quick-settings/#close-game) ends the emulator and gives it time to save.
- **RetroArch's own menu** opens when you press both sticks in, or from the quick settings.
- What you change inside an emulator stays. Uchii only sets the folders and the controller again.

## The full guide

[Emulated games on GitHub](https://github.com/spicybackend/uchii/blob/main/docs/emulation.md) has more for each system, what has been tried, and what to do when something goes wrong.

## Next

- [Playing emulated games](/docs/emulated-play/): states, fast forward, covers and borders.
- [Quick settings](/docs/quick-settings/): volume, brightness and closing a game.
