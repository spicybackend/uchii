# Emulated games

Uchii finds your ROMs, gives each system a tile, and starts a game straight away in the right emulator, full screen and with your controller. This page shows how to set that up.

This page is about Linux. It works on Windows too, where some things differ: see [the guide on the website](https://uchii.spicybackend.dev/docs/emulated/). Uchii brings no games, no BIOS files and no links to them: use copies of what you own.

**[Quick start](#quick-start)** · **[Which emulator for which system](#which-emulator-for-which-system)** · **[ROMs](#roms)** · **[BIOS files](#bios-files)** · **[Set up an emulator](#set-up-an-emulator)** · **[Saves](#saves)** · **[Covers and system art](#covers-and-system-art)** · **[When something goes wrong](#when-something-goes-wrong)**

## Quick start

1. Put your ROMs in `~/Emulation/roms` or `~/ROMs`, at best in a folder for each system. The same folders on a card or drive work too.
2. Open a system's tile on the home screen. If it says **Needs an emulator**, press the menu button and choose **Install**. It needs no password.
3. If it says **Needs a BIOS file**, add the folder yours is in.
4. Pick a game.

Everything else is in **Menu > Settings > Emulated games**.

## Which emulator for which system

| System | Emulator | BIOS file |
|---|---|---|
| NES, SNES, Nintendo 64 | RetroArch | No |
| Game Boy, Game Boy Color, Game Boy Advance | RetroArch | No |
| Nintendo DS | melonDS | No |
| Nintendo 3DS | RetroArch, or Azahar | No |
| GameCube, Wii | Dolphin | No |
| Wii U | Cemu | No |
| PlayStation | RetroArch | Some games |
| PlayStation 2 | PCSX2 | **Yes** |
| PlayStation Portable | PPSSPP | No |
| Master System, Game Gear, Mega Drive, 32X | RetroArch | No |
| Mega CD | RetroArch | **Yes**, one for each region |
| Saturn, Dreamcast | RetroArch | Some games |
| Neo Geo, arcade | RetroArch | Some games |
| Nintendo Switch, PlayStation 3 | [One you installed yourself](#an-emulator-uchii-does-not-know) | Set up in that emulator |

RetroArch plays each system with a part of its own, called a core. Uchii fetches the core when you start the first game of a system, which needs internet once.

### Nintendo 3DS

RetroArch comes first here, with the core made from Azahar. Azahar as an app closes at the start on some computers, a Legion Go among them. That is a fault in its version 2127.1.1. When a newer one is out you can switch: open the system from **Settings > Emulated games > Systems** and change **Games start with**. The two do not share saves.

## ROMs

Uchii looks in these folders, in your home folder and on every card and drive:

- `Emulation/roms`, as EmuDeck makes it
- `retrodeck/roms`
- `ROMs`

Do you use another program already? Uchii also takes the folder that EmuDeck, RetroDECK or ES-DE has in its own settings, wherever it is, and on Windows `RetroBat\roms` in your home folder and on every drive. It only reads those settings. A whole drive or your whole home folder does not count: add a folder on it instead.

Yours are somewhere else? Add any folder in **Settings > Emulated games > ROM folders**. Uchii never changes or deletes the files you put there. A folder it found by itself can be taken off the list there too, and stays off.

**Which system a game is for** comes from the folder's name first (`snes`, `Super Nintendo` and `sfc` all work), then from the type of file, then from a look inside. If that is not enough, Uchii asks once for the whole folder, under **Which system are these for?**

After you add games, choose **Settings > Games and accounts > Look for games again**.

**From your own server:** connect [RomM](https://romm.app) 5.0 or newer in **Settings > Games and accounts**, and its games stand among the others with a small cloud. Choose one to download it into the folder of its system. **Remove download** in its menu deletes it again: only what Uchii downloaded itself, and only if it has not changed since. **Send to RomM** in the menu of your own games puts them on the server (RomM 5.5 or newer). [How to set it up](https://uchii.spicybackend.dev/docs/romm/).

## BIOS files

Put them in any folder, under any name: Uchii knows a BIOS file by what is in it. It looks in `Emulation/bios` and `retrodeck/bios` by itself, in the BIOS folder that EmuDeck or RetroDECK has in its settings, and in a folder named `bios` beside each ROM folder. Add another folder in **Settings > Emulated games > BIOS folders**.

- A system's page says what is still missing, and **Y** there opens it.
- With more than one for **PlayStation 2**, a game gets the one of its own region if its file name tells, such as `(USA)` or `(Europe)`. Otherwise it gets the newest.
- A file that Uchii does not find is damaged, changed or not on its list.

## Set up an emulator

### Let Uchii install it

Open **Settings > Emulated games > Emulators**, pick one and choose **Install**. You see how large it is and how far it is, and can stop it. It goes on while you do something else. They come from [Flathub](https://flathub.org), for your user only.

### Use one you have

Uchii finds the emulators in the table above by itself, whether they are Flatpaks, programs from your distribution, or AppImages in `~/Applications`, `~/AppImages` or `~/.local/bin`.

**Uchii's settings or your own?** Each emulator has a **Settings** row with two choices:

| | Uchii's | Your own |
|---|---|---|
| Full screen, controller and BIOS files | Set up for you | As you set them up |
| Saves | In Uchii's folder | Where the emulator keeps them |
| Used at first for | An emulator that is new here | One you used before |

Uchii never changes your own settings. Switch at any time, but note that each side has its own saves.

### An emulator Uchii does not know

1. Install it yourself and start it once, to set up its controller, keys and firmware there.
2. In Uchii, open **Settings > Emulated games > Emulators > Add your own**.
3. Choose **An app from the software store** for a Flatpak, or **A program or an AppImage** for a file.
4. Say which system it is for.
5. If games do not start, open it in the list and change its **Command**. These are the words the emulator gets, and `{game}` stands for the game. Many want something like `--fullscreen {game}`; its own help tells.

For Switch games this is the only way. Uchii does not name, install or link to a Switch emulator.

### Another emulator for one game or system

- **One game:** choose **More** on it, then **Start with**.
- **A whole system:** **Settings > Emulated games > Systems**, then **Games start with**. The row is there once two of its emulators are installed.

Saves of one emulator may not work in another.

## While you play

- **Close game** in the quick settings ends any emulator and gives it time to save. On a handheld with InputPlumber they open over the game.
- The quick settings also have what the emulator itself can do, when it uses Uchii's settings:

  | | Save and load state | Slots | Fast forward, restart | Its own menu |
  |---|---|---|---|---|
  | RetroArch | Yes | 0 to 9 | Yes | Yes |
  | PCSX2 | Yes | In its menu | | Yes |
  | Dolphin, melonDS | Yes | 1 to 8 | | |
  | PPSSPP | In its menu | In its menu | | Yes |

  Press left or right on **Save slot** to choose where to save and load. Saving again in a slot replaces what was in it. A game starts with the slot you saved last, except in Dolphin, which starts with slot 1. The game's own saves are apart from all this.
- **Close a game with or without your place** in RetroArch and PCSX2: **Save and close** keeps it, **Close without saving** leaves the one from before. If you leave in the emulator itself, close Uchii or end the game from Steam, it is always saved. It is apart from your slots, and the one before it is kept too. For RetroArch the quick settings have it left of the first **Save slot**, as **When you closed it**. The other emulators cannot do this: save in the game or in a slot before you close them.
- **Pause under the quick settings:** turn on **Settings > Emulated games > Pause while quick settings are open**, and a game in RetroArch, PCSX2, Dolphin, PPSSPP, melonDS or Azahar stands still until you close them. On Windows it works in the first four.
- **Go straight back to where you were:** a game in RetroArch or PCSX2 starts at the state you saved last from the quick settings, or where you were when you closed it, whichever is newer. **Settings > Emulated games > Start at your last saved state** turns it off.
  - If the game itself has saved since then, it starts as usual, so that nothing newer is lost. The state is still there, in **Load state**.
  - To begin from the start, choose **Restart** in the quick settings.
  - It does not work for Dreamcast, Mega CD and Saturn, where games can share one save. There you can load it by hand.
  - RetroAchievements' hardcore mode allows no loading of states, so there every game starts as usual.
- **Fast forward** with two buttons: hold **View** and **RT**, or, where Uchii's quick settings open over games, the button for those and **RT**. In **Settings > Controls > Shortcuts in emulated games** you press the buttons you want instead, or choose that pressing them turns it on and off.
  - It works in RetroArch, PCSX2, Dolphin, PPSSPP and melonDS, with Uchii's settings for them.
  - A short press of the quick settings button still opens the quick settings. On a Legion Go it is the right Legion button, or Menu when they are swapped.
  - **Speed** on the page **Fast forward** in there goes from 1.25x to 3x, or **Fastest**. It works in RetroArch, PCSX2, PPSSPP and melonDS, from the next start of a game. Dolphin always goes as fast as it can. On **Fastest** Uchii sets nothing, so a speed you chose in the emulator counts, and PCSX2 keeps to its own 2x.
  - In melonDS it is always RT alone. Game Boy games in Gambatte speed up with RT alone too.
- **Save and load with two buttons:** hold the same button as for fast forward and press **X** to save or **Y** to load. You can choose others on the same page.
  - It is always the slot that the quick settings show. PCSX2 has its own, which you choose in its menu.
  - It works in RetroArch, Dolphin, melonDS and PCSX2, with Uchii's settings for them.
  - Where you hold **View** or **Menu** it is off at first, because the game gets those two as well.
  - RetroArch saves or loads when you let go of the held button. In the others it happens at once.
  - RetroArch and Dolphin keep X and Y from the game as long as the first button is held, PCSX2 and melonDS do not. The same goes for the button that fast forwards, which PPSSPP keeps back too. A button that is still down when you let go of the first one reaches the game.
  - Loading this way does not ask first. **Undo load** in the quick settings takes it back in Dolphin and melonDS, and RetroArch's menu has **Save States > Undo Load State**. PCSX2 has nothing for that.
  - The state you replace is kept once: in `saves/<system>/replaced` for RetroArch and melonDS. Dolphin calls it `lastState.sav`, PCSX2 adds `.backup`.
- **RetroArch's own menu** opens when you press both sticks in.
- **Wii games** get a Wii Remote and Nunchuk. Choose a Wii Remote sideways, Classic Controller or GameCube controller in **Settings > Controls > Wii controller**, or for one game in its menu. The page shows what each of your buttons does and lets you change it.
- What you change inside an emulator stays. Uchii only sets the folders and the controller again. If you choose a Wii controller in Uchii, that counts, and the one you set up in Dolphin is kept as a profile there.

## Saves

With Uchii's settings, saves are in `~/.local/share/uchii/saves`, or `%APPDATA%\uchii\saves` on Windows, in one folder for each system. They stay when you remove a game or an emulator. On Linux only `uninstall.sh --saves` removes them, with the older copies in `earlier` and `earlier_cards`. On Windows they are in the same folder as the settings, so see [how to keep them](https://uchii.spicybackend.dev/docs/update-remove/#remove) before you delete that.

Saves from another setup, such as EmuDeck, are not brought over. To keep using them, set that emulator to **Your own** settings.

## Covers and system art

- **Games** get covers from [libretro](https://thumbnails.libretro.com) for a whole system when you open it. Turn that off with **Covers from libretro**. Their server sees the names of the games it is asked for.
- **Whole or square:** press **LT** or **RT** on a system's page. Whole covers have the shape of that system's boxes. Uchii remembers it for each system, and the home screen stays square.
- **How far it is** shows at the top right. Go up to it from the top row, or tap it, to stop it or try again. **Activity** in the quick settings does the same.
- **Any game or system** can have another cover, banner or logo from [SteamGridDB](https://www.steamgriddb.com): choose **More** on its tile, then **Change artwork**. It needs a [free key](../README.md#accounts).
  - **The wrong game, or nothing?** Press **Y** there and search by another name. Uchii remembers what you pick for that game; **Automatic** in the same search takes it back.

## Borders

Older games do not fill a wide screen. By default the rest is black. To put a border there instead, choose **More** on the tile of a system or a game, then **Change artwork > Border**. A game follows its system until you choose for it.

- **Drawn by Uchii**: handhelds, televisions and dots, made for the size of your screen.
- **By NyNy77 and Nosh01**, from [libretro's collection](https://github.com/libretro/overlay-borders). Uchii fetches them from GitHub when you open the page.

There are borders for the systems up to the Dreamcast that show one picture of a known shape, so not for the DS, 3DS and arcade games. They need RetroArch with **Uchii's** settings.

## When something goes wrong

| What you see | What to try |
|---|---|
| A system has no tile | Is its folder in **ROM folders**, and did you look for games again? A system without a known emulator gets a tile once you add one |
| A game is missing | It may wait under **Which system are these for?** |
| **It closed again right away** | Try the game in another emulator with **Start with**. If no game of that system starts, the emulator or a BIOS file is the likely cause |
| The game runs but the buttons do nothing | With **Your own** settings, set up the controller in the emulator, or switch to **Uchii's** |
| Steam says **Game already running** | An emulator outlived Uchii. Close it in Desktop Mode, or restart the device |

Still stuck? [Open an issue](https://github.com/spicybackend/uchii/issues) with the system, the emulator and your device. Uchii's log is in `~/.local/share/uchii/logs`.

## What has been tried

With free test programs, not with commercial games:

| | Legion Go with Bazzite | A computer with Arch |
|---|---|---|
| Runs, with the controller | GBA, N64, 3DS, GameCube, Wii U, PlayStation 2 | GBA, SNES, N64, Mega Drive, Dreamcast, PlayStation, 3DS, GameCube |
| Runs, controller not checked | DS, PSP | DS, PSP, Wii U |
| Not tried | Every other system | Every other system |
