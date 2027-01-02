---
title: Quick settings
description: Change volume, brightness and power from a panel at the side, on the home screen or over a game.
order: 8
---

Quick settings is a panel at the side of the screen for the things you change most. Open it with your [Uchii button](/docs/controls/#the-uchii-button), **View** or **F1**, or choose **Quick settings** in the menu.

## What it holds

On a device with a battery, its level sits at the top. Below it:

| Row | What it does |
|---|---|
| **Volume** | Left and right change it. You can drag the bar too |
| **Brightness** | The same, for the screen |
| **Power** | **Quiet**, **Balanced** or **Performance**. Left and right, or **A**, change it |
| **Activity** | What Uchii is doing, such as fetching covers or installing an emulator, and what went wrong. Shows only when there is something |
| **Uchii settings** | Opens Uchii's settings |
| **Sleep** | Puts the device to sleep |
| **Steam menu** | Opens Steam's own menu |
| **Steam quick access** | Opens Steam's own quick access menu |

A row only shows when your device offers it. The two Steam rows need a handheld whose extra buttons Uchii found, such as the Legion Go. They sit at the bottom, apart from the rest. Over a game, they show only if it is one from Steam.

On Windows, these rows are new. Volume and power were tried there, brightness and sleep not yet.

### Power mode is missing

When Steam started Uchii, as it does in Game Mode, the **Power** row does not show. SteamOS Manager, which changes the power mode, refuses requests from programs that Steam started.

## Over a game

On a Linux handheld with [InputPlumber](https://github.com/ShadowBlip/InputPlumber), such as one with Bazzite or SteamOS, quick settings can open over a game too. This needs:

- Steam's **Game Mode**
- a game you started from Uchii
- a button for it, in **Settings > Controls > Uchii button** (there is one at first)

Press that button, on a Legion Go **Legion R** unless you chose another, and the panel opens over the game almost at once. In the first seconds of a game, or right after you closed it, it can take up to a second. Uchii keeps the panel ready while you play, which takes about 150 MB of memory. That is free again when the game ends.

### With any other controller

Hold **View** and **Menu** together for about half a second, in a game you started from Uchii. That works for a controller you connect to a handheld, and on a PC with Linux or Windows. On a PlayStation controller these are **Create** and **Options**, on a Nintendo one **Minus** and **Plus**.

**Settings > Controls > Uchii button** changes it, for each kind of controller if you like: hold the Xbox button instead, press a button on the back, or nothing. See [Controls](/docs/controls/#on-a-controller-you-connect).

- The game gets **View** and **Menu** too, so it may pause or open its map.
- A short press of the Xbox button still opens Steam or Game Bar. Hold it again to close the panel.
- Some games are hidden behind the panel on a Linux desktop until you close it. They go on meanwhile.
- If a controller does nothing on Linux, your user may not be allowed to read it. Steam's own installer sets that up for most controllers.

Over a game it holds **Volume**, **Brightness**, **Sleep** and **Close game**, and Steam's two menus if the game is from Steam. While it is open, use the D-pad or either stick to move, **A** to choose and **B** to close. The game gets none of those presses.

### On Windows

Press **Ctrl + Alt + F1** in a game you started from Uchii, and again to close the panel. It holds **Volume**, **Brightness**, **Sleep** and [Close game](#close-game), as far as your device has them. Over an emulated game it also has the rows [below](#emulated-games). Saving and loading there was tried with RetroArch, Dolphin and PCSX2. An emulator that runs with your own settings only has **Restart game**. On Windows that is always so for melonDS and Azahar. Cemu has the same rows with any settings.

On Windows the panel starts when you open it, so it takes a moment longer and uses no memory while you play.

On a ROG Ally or Legion Go, the right extra button does the same. The software of its maker may open too, as Windows tells both. This is new, and was only tried with simulated buttons.

The panel shows over games in a window or in borderless full screen. In exclusive full screen the game may minimise.

### Emulated games

Over an emulated game there are rows for what the emulator can do. RetroArch has nearly all of them, and the others some. **Restart game** is always there:

| Row | What it does |
|---|---|
| **Save slot** | Left and right choose where to save and load. Left of the first slot is **When you closed it** |
| **Save state** | Keeps the game exactly as it is now |
| **Load state** | Goes back to it, after asking once more |
| **Undo load** | Goes back to where you were before you loaded, in Dolphin and melonDS. Shows after you loaded a state |
| **Fast forward** | **On** or **Off** |
| **Restart game** | Starts it from the beginning, after asking once more. RetroArch does that at once. In the others the game closes and opens again, which takes a few seconds |
| **Swap TV and GamePad** | In Cemu, shows the other screen of the Wii U. Choose it again to go back |
| **Cemu menu** | Shows Cemu's own menu at the top of the screen, for touch, trackpad or mouse. Choose it again to hide it. With Uchii's settings it is on the **Display** page |
| **Display** | [The picture of the game](/docs/emulated-play/#display): resolution, shape, screen effects and more. The emulator's own menu, such as **RetroArch menu**, is on that page too |

The game goes on while the panel is open. It can [pause instead](/docs/emulated-play/#pause-while-quick-settings-are-open).

Below the rows it says which buttons do this [without the panel](/docs/emulated-play/#with-two-buttons).

Cemu has no save states, and no way for Uchii to pause it or fast forward. Save in the game.

More in [Playing emulated games](/docs/emulated-play/).

### Close game

Over a game, the panel has a **Close game** row. It works for any game, from Steam, Epic, an emulator or elsewhere.

1. Choose **Close game**.
2. The row asks once more. In an emulator that cannot save your place it says what helps, such as **Sure? Use Save state first**. Choose it again to go on, or move away to keep playing. On Windows it names the window that closes, such as **Sure? This closes Notepad**, because anything can be in front there.
3. Uchii asks the game to close, as if you had closed its window, so it can save first if it can.
4. If the game is still there after six seconds, Uchii ends it.

Over a game in RetroArch or PCSX2 there are two rows instead:

| Row | What it does |
|---|---|
| **Save and close** | Keeps your place and closes the game. It asks first only when that was never tried with this game |
| **Close without saving** | Closes it after asking once more. Your place from the last time stays |

Steam, Heroic and the Epic Games Launcher themselves stay open, as they may still have saves to sync.

If an emulated game still runs while you are in Uchii, Uchii's menu has the same rows. More about [what is saved then](/docs/emulated-play/#saved-when-you-close-a-game).

## Activity

When you start something that takes a while, such as installing an emulator, the status bar at the top grows to say so, and what came of it. What Uchii does by itself, such as fetching covers, only shows a small ring. An orange dot means that something needs you, or went wrong, and you have not looked yet.

Go up to the status bar from the top row and press **A**, or tap it, to open **Activity**. It is in the quick settings too. It has up to three parts:

- **Needs you**: a folder of ROMs Uchii has a question about, a key that is not accepted, or downloads that wait for your server. Each stays until it is solved.
- **Now**: what Uchii is doing, and how far it is.
- **Earlier**: what happened, and when.

The word at the end of a row says what **A** does there: **Answer**, **Fix**, **Stop**, **Go on** with something you stopped, **Try again**, or **Show**.

Many games you send or download at once are one line, with one count for all of them. Press **A** on it for the details: the game on its way, how far it is, and what comes next. **Stop sending** or **Stop downloading** is in there too.

Nothing is told while you play. It waits until you are back.

### Which messages appear

**Settings > Sounds and messages** has a row for each kind: new games, covers and artwork, downloads, saves, emulators, achievements and new versions.

| Choice | What the status bar says |
|---|---|
| **All** | Everything, as at first |
| **Only problems** | Only what went wrong or has to wait |
| **Off** | Nothing of that kind |

**Activity** still keeps every line. What only you can solve always shows: two saves to choose from, a key that is not accepted, a full drive, a game that did not start, or a place in a game that could not be saved.

**Ring while Uchii works by itself** turns off the small ring. What you started yourself still says how far it is.

## Steam's menus

Uchii's quick settings do not replace Steam's. Choose **Steam menu** or **Steam quick access** to open them, whatever the buttons are set to. Over a game that is not from Steam they are left out, and the Steam button still opens them. To give the buttons back to Steam altogether, choose **None**, see [Controls](/docs/controls/#the-uchii-button).
