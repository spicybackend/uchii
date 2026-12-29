---
title: Playing emulated games
description: Save where you are, go straight back to it, speed a game up, and choose covers and borders.
order: 6
---

Your games are there and start? This page is about what you can do with them. To set them up, see [Emulated games](/docs/emulated/).

<p class="callout note">What is here needs <strong>Uchii's</strong> settings for the emulator, which it has unless you chose <strong>Your own</strong>.</p>

## Save and load a state

A state is the game exactly as it is at that moment, even where the game itself cannot save. Open the [quick settings](/docs/quick-settings/#over-a-game) over the game:

- **Save slot**: press left or right to choose where to save and load. Saving again in a slot replaces what was in it.
- **Save state** keeps the game as it is now.
- **Load state** goes back to it. It says how long ago that was where Uchii can tell, and asks once more first.

What each emulator can do from there:

| Emulator | Save and load state | Slots | Fast forward, restart | Its own menu |
|---|---|---|---|---|
| RetroArch | Yes | 0 to 9 | Yes | Yes |
| PCSX2 | Yes | In its menu | No | Yes |
| Dolphin, melonDS | Yes | 1 to 8 | No | No |
| PPSSPP | In its menu | In its menu | No | Yes |

States are apart from the saves the game makes itself.

### Go straight back to where you were

Turn on **Settings > Emulated games > Start at your last saved state**. A game in RetroArch then starts at the state you saved last from the quick settings. It is off at first.

- If the game itself has saved since then, it starts as usual, so nothing newer is lost. Your state is still there under **Load state**.
- To begin from the start, choose **Restart game** in the quick settings.
- It does not work for Dreamcast, Mega CD and Saturn, where games can share one save.

## Fast forward

Hold **View** and press **RT** to speed a game up. Let go, and it runs as usual again. To change that, open **Settings > Controls > Fast forward in emulated games**:

| Setting | Choices | What it does |
|---|---|---|
| **Fast forward** | **While held**, **On and off**, **Off** | Keep the buttons down, or press them once to start and once to stop |
| **Hold down** | **View**, **Menu**, **Right Legion button** | The first button. The last choice shows only where Uchii's quick settings open over games, and a short press still opens those |
| **And press** | **RT**, **RB**, **LB**, **X**, **Y** | The second button |

A change counts from the next time you start a game. If you [swapped the Legion buttons](/docs/controls/#with-the-swap-on) with View and Menu, hold the **left Legion button** instead of View. The settings, and the quick settings over a game, name the buttons you really press.

It works in RetroArch, PCSX2, Dolphin, PPSSPP and melonDS. In DS games it is always RT alone, and many Game Boy games speed up with RT alone too.

## Whole or square covers

On the page of a system, press **LT** or **RT** to switch between square covers and whole ones, in the shape of that system's boxes: wide for Nintendo 64, tall for PSP. Uchii remembers it for each system. The home screen stays square.

The same choice is in **Settings > Emulated games > Systems**: pick the system, then **Covers on its page**.

**LB** and **RB** jump to the letter before or after.

## Where covers come from

They come from libretro, without a key, when you open a system. Its server sees the names of the games it is asked for. Turn this off with **Settings > Emulated games > Covers from libretro**. How far it is shows in [Activity](/docs/quick-settings/#activity).

With a [SteamGridDB key](/docs/accounts/), any game or system can have another cover, banner or logo: choose **More** on its tile, then **Change artwork**. If it finds the wrong game, [search by another name](/docs/home/#achievements-and-artwork).

## Borders

Older games do not fill a wide screen, and the rest is black at first. To put a border there, choose **More** on the tile of a system or a game, then **Change artwork > Border**. A game has the border of its system until you choose one for it.

- **Drawn by Uchii**: handhelds, televisions and dots, made for the size of your screen.
- **By NyNy77 and Nosh01**, from [libretro's collection](https://github.com/libretro/overlay-borders). Uchii fetches them from GitHub when you open that page.

Borders work in RetroArch, for the systems up to the Dreamcast. DS, 3DS and arcade games have none, as their pictures come in too many shapes.

## Next

- [Quick settings](/docs/quick-settings/): what else opens over a game.
- [Controls](/docs/controls/): the buttons, and how to change them.
