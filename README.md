<div align="center">

<img src="docs/images/banner.webp" alt="Uchii" width="100%">

A cosy home screen for your games on handheld PCs. Made for the controller, for Linux and Windows.

[![Latest release](https://img.shields.io/github/v/release/spicybackend/uchii?color=0AA5DE&label=download)](https://github.com/spicybackend/uchii/releases/latest)
[![CI](https://github.com/spicybackend/uchii/actions/workflows/ci.yml/badge.svg)](https://github.com/spicybackend/uchii/actions/workflows/ci.yml)
[![Licence: GPL-3.0](https://img.shields.io/badge/licence-GPL--3.0-74AB16)](LICENSE)

**[Install](#install)** · **[Add it to Steam](#add-it-to-steam)** · **[Controls](#controls)** · **[Emulated games](docs/emulation.md)** · **[What's new](CHANGELOG.md)**

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/home-dark.webp">
  <img src="docs/images/home-light.webp" alt="The home screen: a large banner for the chosen game, with games and widgets in a grid below it" width="100%">
</picture>

<sub>The games in these pictures are made up.</sub>

</div>

*Uchi* is Japanese for home. Uchii puts the games you have installed on one calm screen, set out just how you like, and gets out of the way when you play.

## What it does

- **Your games together.** Installed Steam games, and Epic games, whether you installed them with the [Epic Games Launcher](https://launcher.epicgames.com) or with [Heroic](https://heroicgameslauncher.com). On Windows, games from the Xbox app too.
- **Your ROMs too.** Uchii finds them in any folder, tidy or not, gives each system a page with covers, and starts a game straight away in its emulator. It can install the emulator for you, or use one you installed yourself. On Windows this is new.
- **Games from your own server.** Connect [RomM](https://romm.app), and the ROMs you keep at home stand among the others. Download one when you want to play it. Your saves can stay on it too, so you go on with a game on another device, and you can send games from your device to it. [How to set it up](https://uchii.spicybackend.dev/docs/romm/).
- **A home you arrange.** Hold X on any tile to move it where you like, or keep your games sorted by last played, install date, name or play time. Add widgets: continue playing, most played, a calendar of the days you played, a clock, your screenshots and more.
- **Quick settings.** Volume, brightness and power. On a handheld with [InputPlumber](https://github.com/ShadowBlip/InputPlumber) they open over a running game too, and can close it. Over an emulated game they also save, load and change the picture.
- **Your colours.** Light, dark or by the time of day, with seven accent colours or your own.
- **Achievements.** From Steam, and from RetroAchievements with your key.
- **Better art.** Covers, banners and logos for games and systems from SteamGridDB, with your key.
- **Light on the battery.** About 6% of one processor core at rest on a Legion Go, and trailers stay off until you turn them on.

| Accent colours | Quick settings |
|---|---|
| <picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/accent-dark.webp"><img src="docs/images/accent.webp" alt="Choosing an accent colour, with the home screen changing behind it"></picture> | <picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/quick-dark.webp"><img src="docs/images/quick.webp" alt="Quick settings beside the home screen"></picture> |
| **Search** | **Widgets** |
| <picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/search-dark.webp"><img src="docs/images/search.webp" alt="Searching with the on-screen keyboard"></picture> | <picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/widgets-dark.webp"><img src="docs/images/widgets.webp" alt="The list of widgets to add"></picture> |

## Install

| Your device | How | State |
|---|---|---|
| Legion Go with Bazzite | [Linux handhelds](#linux-handhelds) | Used and tested here |
| Steam Deck, ROG Ally, Legion Go S and others with SteamOS or Bazzite | [Linux handhelds](#linux-handhelds) | Should work, not officially tested |
| A Linux computer | [Linux computers](#linux-computers) | Checked that it starts on Ubuntu 22.04, Debian 12, Fedora 41 and Arch |
| A handheld or computer with Windows | [Windows](#windows) | Early: tried on Windows 11 in a virtual machine, not on a handheld |

Tried it on something else? Please [say how it went](https://github.com/spicybackend/uchii/issues).

### Linux handhelds

1. Hold the power button and choose **Switch to Desktop**. Open Steam there once.
2. Open a terminal (Konsole or Ptyxis) and paste this:

   ```sh
   mkdir -p ~/Downloads/uchii
   curl -fL -o ~/Downloads/uchii.tar.gz https://github.com/spicybackend/uchii/releases/latest/download/uchii-linux-x86_64.tar.gz \
     && tar xzf ~/Downloads/uchii.tar.gz -C ~/Downloads/uchii --strip-components=1 \
     && ~/Downloads/uchii/install.sh
   ```

   It needs no password and touches only your own folders.
3. Go back to **Game Mode**. Uchii is in your library under **Non-Steam**. Restart Steam once if its cover is missing.

### Linux computers

Paste the lines from step 2 above. Uchii appears in your applications menu. It needs a 64-bit system with glibc 2.34 or newer, and Steam, the Epic Games Launcher or Heroic for the games.

### Windows

1. Download [uchii-windows-x86_64.zip](https://github.com/spicybackend/uchii/releases/latest/download/uchii-windows-x86_64.zip) and unpack it to a folder that can stay, such as `C:\Games\Uchii`.
2. Start `uchii.exe`. It is not signed, so Windows may warn you: choose **More info**, then **Run anyway**.

**Ctrl + Alt + F1** opens the quick settings over a game. What does not work on Windows yet is in [the guide](https://uchii.spicybackend.dev/docs/install/#windows).

### Update or remove

Run the same lines again to update, or replace the folder on Windows. Your settings stay. **Settings > Help and about** tells you when there is a new version, if you ask it to.

To remove it on Linux, run `~/.local/lib/uchii/uninstall.sh`. Add `--all` to remove your settings too. The saves of your ROM games, and older copies of them, stay unless you also add `--saves`.

On Windows, delete the folder you unpacked. Your settings are in `%APPDATA%\uchii`, and **so are the saves of your ROM games**: keep `saves`, `earlier` and `earlier_cards` in there. [More about removing it](https://uchii.spicybackend.dev/docs/update-remove/#remove).

## Add it to Steam

From Steam, Uchii runs in Game Mode and your controller works in it. **On SteamOS and Bazzite the installer does this for you.** Everywhere else:

1. In Steam on the desktop, choose **Games > Add a Non-Steam Game to My Library**.
2. Tick **Uchii** and choose **Add Selected Programs**. On Windows, choose **Browse** and pick `uchii.exe`.
3. Start Uchii from Steam once, close it, and restart Steam.

Uchii gives its own library page a cover, banner and logo. Steam only shows them after a restart. It never replaces art you chose yourself.

<img src="docs/images/steam-page.webp" alt="Uchii's page in the Steam library, with its own banner and logo" width="100%">

<details>
<summary><b>The art did not appear, or you want to set it by hand</b></summary>
<br>

Save the pictures below, then in Steam on the desktop:

| | Picture | Where to set it |
|---|---|---|
| Cover | [cover.png](app/steam/cover.png) (600 x 900) | In the library, right-click Uchii > Manage > Set custom artwork |
| Wide cover | [wide.png](app/steam/wide.png) (920 x 430) | The same, while Uchii is first under Recent Games |
| Banner | [hero.png](app/steam/hero.png) (1920 x 620) | On Uchii's page, right-click the banner > Set Custom Background |
| Logo | [logo.png](app/steam/logo.png) (640 x 380) | On Uchii's page, right-click the banner > Set Custom Logo |
| Icon | [icon.png](packaging/icon.png) (256 x 256) | Right-click Uchii > Properties > Shortcut, then click the icon |

</details>

## Controls

| Controller | Keyboard | |
|---|---|---|
| D-pad, either stick | Arrows | Move |
| A | Enter | Play |
| Hold A | Hold Enter | Open the menu of a game or widget |
| B | Escape | Back |
| X | F2 | The same menu: move, achievements, artwork, or change a widget |
| Hold X | Hold F2 | Move a game or widget |
| Y | F3, or just type | Search. On the page of a system: what it still needs |
| LT, RT | +, - | Bigger, smaller. On the page of a system: square or whole covers |
| LB, RB | Page Up, Page Down | Skip a screenful. On the page of a system: the letter before or after. In the settings: the group before or after |
| Menu, left Legion button | Tab | Menu and settings |
| View, right Legion button | F1 | Quick settings |

Touch works too: drag to scroll, tap to choose, tap again to play, hold for a menu. With a mouse or trackpad, the ring follows the hand and one click plays. After **Move**, drag the tile or tap where it belongs. If your hands expect A and B the other way round, swap them in **Settings > Controls**.

The table has the names of an Xbox controller. On screen you see those of the controller you use: Xbox, PlayStation, Nintendo or Steam Deck. If Uchii guesses wrong, choose them in **Settings > Controls > Button icons**. While you use a keyboard, you see its keys instead.

<details>
<summary><b>One button for quick settings</b></summary>
<br>

One button opens the quick settings, in Uchii and over a game, and you hold it for shortcuts in emulated games. On a Legion Go it is the right Legion button. **Settings > Controls > Uchii button** shows what each button does and lets you take another: the left one, Menu, View, one on the back, or none. What the others do follows from that, so no game is without View or Menu. A controller you connect has a choice of its own. Your own button map returns when Uchii closes.

</details>

## Emulated games

Put your ROMs in `~/Emulation/roms` or `~/ROMs`, on the device or a card, and open a system's tile. Uchii installs the emulator if you have none, knows BIOS files by what is in them, and keeps the saves in one place. It brings no games and no BIOS files: use copies of what you own.

**[How to set up emulated games](docs/emulation.md)** has the emulator for each system, BIOS files, saves, and how to add an emulator of your own.

## Accounts

You need none. To add one, open it in **Settings > Games and accounts** and scan the code with a phone on the same Wi-Fi, then paste your key there.

- **SteamGridDB** for more covers: [get a key](https://www.steamgriddb.com/profile/preferences/api)
- **RetroAchievements** for your points and progress: [get a key](https://retroachievements.org/settings)

## Privacy

Uchii has no account, no ads and no tracking.

- It **reads** the files Steam, the Epic Games Launcher, Heroic and, on Windows, the Xbox app keep on your computer: installed games, play time, achievements, artwork and screenshots. Of the Epic Games Launcher it opens only the list of games and their pictures.
- It **writes** nothing there except its own cover, banner and logo in Steam.
- It **fetches** missing art from Steam's and Epic's servers, and trailers only if you turn them on.
- With ROMs it also **fetches** covers from libretro's picture server, which sees the names of the games in the systems you open. You can turn that off. RetroArch's cores come from libretro and emulators from Flathub, only when you start or install one. Borders made by the community come from GitHub, only when you open the page to choose one.
- It **reads** your ROMs and BIOS files, and never changes or deletes those you put there. If you connect your own RomM server, it **writes** the games you download into your ROM folders, never over a file that is there. It **deletes** one of them only when you choose **Remove download**, and only if the file has not changed since.
- From that server it **fetches** the list of your games, their covers and the games you download. Nobody else is asked. It adds a game to the server only when you choose **Send to RomM**, and never changes, replaces or deletes one there. If you turn on **Keep saves on RomM**, it also **sends** the saves of your games in RetroArch and PCSX2 there and fetches them again. It never deletes one, here or there.
- It asks GitHub for the newest version of Uchii only when you choose that, or now and then if you turn on **Check by itself**. It never installs one by itself.
- It **sends** a report when something breaks only if you say so: one at a time, or always, in **Settings > Help and about > Problems and reports**. A report has the version, your device, the controllers and what went wrong. It leaves out names of games, files and people. Reports go to [Sentry](https://sentry.io), which is told not to keep your IP address or look up where you are.
- Your **keys** stay on your computer, readable only by you, and go only to the service they are for.
- Settings, art, logs and the saves of ROM games are in `~/.local/share/uchii`, or `%APPDATA%\uchii` on Windows.

## Help build it

[docs/development.md](docs/development.md) shows how to build Uchii and run it on a handheld over the network. [AGENTS.md](AGENTS.md) has the rules for changes and releases.

## Licence

Uchii is free software under the [GNU General Public License v3.0](LICENSE). Use it, change it and share it. If you share a changed version, share its source under the same licence.

## Thanks

Uchii is made with [Godot](https://godotengine.org), [Nunito](https://github.com/googlefonts/nunito), [Phosphor Icons](https://phosphoricons.com) and [EIRTeam.FFmpeg](https://github.com/EIRTeam/EIRTeam.FFmpeg). Systems and arcade names follow [ES-DE](https://es-de.org), BIOS checksums come from [libretro-database](https://github.com/libretro/libretro-database), and three screen effects for RetroArch from [libretro's shaders](https://github.com/libretro/slang-shaders). Their licences come with every download. The look owes a lot to [Cocoon](https://cocoon-shell.com) and [iiSU](https://iisu.network) on Android.

Uchii is not connected to Valve, Epic Games, Lenovo, ASUS, Microsoft, Nintendo, Sony, Sega or SNK. Steam, Legion Go, ROG Ally, Xbox, PlayStation, Switch and the other names here are trademarks of their owners, used only to say what Uchii works with.
