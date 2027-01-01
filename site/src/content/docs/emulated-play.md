---
title: Playing emulated games
description: Save where you are, at any time or as you close a game, go straight back to it, speed a game up, change its picture, and choose covers and borders.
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

| Emulator | Save and load state | Slots | Fast forward | Its own menu |
|---|---|---|---|---|
| RetroArch | Yes | 0 to 9 | Yes | Yes |
| PCSX2 | Yes | In its menu | No | Yes |
| Dolphin, melonDS | Yes | 1 to 8 | No | No |
| PPSSPP | In its menu | In its menu | No | Yes |

States are apart from the saves the game makes itself.

### With two buttons

You can do the same without opening the quick settings. Hold the button that opens them over a game, on a Legion Go the right Legion button, or **Menu** when they are swapped. Then press another one. It is the button you also hold to [fast forward](#fast-forward).

| Hold it and press | What happens |
|---|---|
| **X** | Saves a state |
| **Y** | Loads it, without asking first |

It always uses the slot that the quick settings show, and the emulator says on screen what it did. It works in RetroArch, Dolphin, melonDS and PCSX2. PCSX2 has a slot of its own, which you choose in its menu; at first it is slot 1.

- **On a handheld where the quick settings open over games** it is on from the start.
- **With View or Menu as the button to hold** it is off at first, because View and Menu are buttons of the game as well, and it reacts to them. Turn it on in **Settings > Controls > Shortcuts in emulated games**, under **Save state** and **Load state**.
- **RetroArch** saves or loads when you let go of the button you hold. In the other emulators it happens at once.
- **The game does not react to the X or Y** in RetroArch and Dolphin, as long as you hold the first button. Hold the first button a moment before you press the other, and let go of X or Y first: the game gets a button that is still down after that. In PCSX2 and melonDS the game reacts to them too, because these emulators cannot hold a button back.
- Presses within a second count once, and nothing happens while the last one is still going on.

### Loaded or saved by mistake?

- **Loaded:** in Dolphin and melonDS, choose **Undo load** in the quick settings. In RetroArch, open **Display > RetroArch menu** there, then **Save States > Undo Load State**. Both only work until you load again or close the game. PCSX2 cannot undo a load.
- **Saved:** the state that was in the slot before is kept once. In RetroArch, **Save States > Undo Save State** brings it back while the game runs. After that, it is a file in `~/.local/share/uchii/saves`, in the folder `replaced` of the system. melonDS has it there too.

### Saved when you close a game

When you close a game in RetroArch or PCSX2, you choose what happens to your place:

- **Save and close** keeps it. Uchii asks once more only the first time with a game, as not every one can do it.
- **Close without saving** leaves everything as it was the last time, after asking once more. What you saved in the game itself stays, of course.

You find both over the game in the [quick settings](/docs/quick-settings/#close-game), in Uchii's own menu, and when you start another game while one still runs.

Your place is kept apart, so your save slots stay as they are. Where nobody can ask you, it is always saved: when you choose **Close Uchii**, leave in the emulator's own menu, or end the game from Steam. Less than ten seconds of playing do not count then.

| Emulator | Your place when you close a game |
|---|---|
| RetroArch | Saved if you want, if the core can. Uchii tells you once if it cannot |
| PCSX2 | Saved if you want |
| Dolphin, melonDS | Not saved. Use **Save state** first |
| PPSSPP | Not saved. Save in its own menu first |
| Azahar, Cemu | Not saved. Save in the game first |

**In RetroArch** you can also go back to it by hand: open the quick settings over the game and press left on **Save slot** until it says **When you closed it**. Then choose **Load state**.

**In PCSX2:**

- The game goes back to your place by itself the next time, unless you turned off [Start at your last saved state](#go-straight-back-to-where-you-were).
- If the game has just saved on its memory card, closing takes up to eight seconds. The card has to be finished first.
- If you leave PCSX2 by closing its window while it is not in full screen, it saves nothing.

### Go straight back to where you were

A game in RetroArch or PCSX2 starts at the state you saved last from the quick settings, or where you were when you closed it, whichever is newer. If you would rather start from the beginning each time, turn off **Settings > Emulated games > Start at your last saved state**.

- If the game itself has saved since then, it starts as usual, so nothing newer is lost. In RetroArch your state is still there under **Load state**.
- All PlayStation 2 games share two memory cards. Uchii looks at which game's part of them has changed, so another game that saves does not matter. If it cannot be sure, the game starts as usual.
- After an update, PCSX2 may not know an older state any more. The game then starts from the beginning, and Uchii tells you. For anything that matters, save in the game too.
- To begin from the start, choose **Restart game** in the quick settings.
- To go on at that state on another device, [keep your saves on your RomM server](/docs/romm/#keep-your-saves-there).
- It does not work for Dreamcast, Mega CD and Saturn, where games can share one save. There you can still load it by hand.
- In the hardcore mode of RetroAchievements no state can be loaded, so every game starts as usual, and closing one has only the one row.

## Pause while quick settings are open

An emulated game goes on under the [quick settings](/docs/quick-settings/#over-a-game) at first. To let it stand still until you close them, turn on **Settings > Emulated games > Pause while quick settings are open**. It counts from the next game you start.

- It works in RetroArch, PCSX2, Dolphin, PPSSPP, melonDS and Azahar, when they use Uchii's settings. Cemu cannot do it.
- The game goes on before anything you pick is done, so saving, loading and closing work as always.
- On the [Display](#display) page the game runs, so that you can see what changes.
- A game you paused yourself stays paused.
- In the hardcore mode of RetroAchievements, RetroArch, PCSX2 and Dolphin do not let you pause again too soon. Then the game goes on.
- If you gave the emulator's pause key to something else in its own settings, that stays, and the game may go on.

**On Windows** it works in RetroArch, PCSX2, Dolphin and PPSSPP, and the game then also pauses when any other window is in front. RetroArch goes on there when its window comes back, also if you had paused the game yourself.

## See all your saves

**Settings > Emulated games > Your saves** lists every game that has something saved, by system, and when that was. Search in it, or open a game to see:

- **On this device**: the save the game made itself, when that was, and how large it is. For PlayStation 2 that is its part of the memory card.
- **Where you closed it**: the place Uchii kept when you closed the game.
- **Save states**: the slots you used.
- **Earlier saves**: copies from before another save took their place. You can go back to one.

The list only shows what there is, and changes nothing. If you [keep your saves on your RomM server](/docs/romm/#see-how-your-saves-stand), the list also shows what is there.

Some emulators keep the saves of all their games together, on a memory card or in one folder, so Uchii cannot tell which game has one. That is so for PSP, GameCube, Wii, Wii U, 3DS, Dreamcast, Mega CD, Saturn, Neo Geo and arcade games. Their system says so in the list, and only a place or a slot that Uchii knows shows up there. With **Your own** settings for an emulator, Uchii does not know where its saves are.

## Achievements

RetroArch, PCSX2, PPSSPP and Dolphin can unlock [RetroAchievements](https://retroachievements.org) in your emulated games, and show it over the game. You sign in once, in each emulator itself. **Settings > Achievements** shows which ones are signed in, and choosing one shows how, step by step.

The same page sets what they show while you play, in the emulators that run with Uchii's settings:

- **Unlocked achievements**. Dolphin always shows these.
- **Progress and challenges**
- **Leaderboards**
- **Sound**

**As it is** leaves each emulator the way it is set up. A change counts from the next game you start.

RetroArch, PPSSPP and Dolphin turn on **hardcore mode** together with achievements. In it no saved state can be loaded, so **Save and close** cannot take you back to your place. The page tells you when it is on. You can turn it off in the emulator.

With a [RetroAchievements key](/docs/accounts/) in Uchii, it also tells you after a game what you unlocked. That key can only read, so it does not sign you in to an emulator.

Steam shows the achievements of its own games by itself. Uchii cannot change that.

## Fast forward

Hold the button that opens [quick settings over a game](/docs/quick-settings/#over-a-game) and press **RT** to speed a game up. Let go, and it runs as usual again. A short press of that button alone still opens the quick settings. RetroArch, Dolphin and PPSSPP keep the second button from the game meanwhile, if you let go of it first. In PCSX2 the game reacts to it too.

| Where you play | Hold | And press |
|---|---|---|
| Legion Go in Game Mode | **Right Legion button** | **RT** |
| The same, with the Legion buttons [swapped](/docs/controls/#with-the-swap-on) | **Menu** | **RT** |
| Anywhere else, or with another controller | **View** | **RT** |

Over a game, the quick settings say which buttons it is. To change them, open **Settings > Controls > Shortcuts in emulated games**. **Button to hold** there counts for saving and loading too, and **Fast forward** has the rest:

| Setting | Choices | What it does |
|---|---|---|
| **Fast forward** | **While held**, **On and off**, **Off** | Keep the buttons down, or press them once to start and once to stop |
| **Buttons** | | Hold the first button you want and press the second. The first can be View, Menu or the quick settings button, the second RT, RB, LB, A, B, X or Y |
| **Speed** | **Fastest**, **1.25x**, **1.5x**, **2x**, **2.5x**, **3x** | How fast the game runs meanwhile, see below |

**Use the usual buttons** on the page before puts all three shortcuts back to how they were at first. It shows only after you changed something. One button cannot do two things: Uchii tells you when another shortcut has it already.

A change counts from the next time you start a game. A button that opens Steam's menu in games cannot be used, and Uchii tells you when you press one.

It works in RetroArch, PCSX2, Dolphin, PPSSPP and melonDS. In DS games it is always RT alone, and many Game Boy games speed up with RT alone too.

### How fast

Not every emulator lets you choose a speed:

| Emulator | On a speed | On **Fastest** |
|---|---|---|
| RetroArch, PPSSPP, melonDS | That speed | As fast as your device can |
| PCSX2 | That speed | 2x, its own choice |
| Dolphin | As fast as your device can | As fast as your device can |

**Fastest** is the first choice. Uchii then sets no speed, so one you chose in the emulator itself counts. A heavy game may not reach the speed you choose. In PSP games, RT alone also speeds up, the more you press it: up to the speed you choose, or 4x on **Fastest**.

## The right controller for a Wii game

Does a Wii game show buttons you cannot find, such as **1** and **2**? Choose **More** on it, then **Wii controller**, and try **Wii Remote sideways**. The page shows what each of your buttons does: [The controller for Wii games](/docs/controls/#the-controller-for-wii-games).

## Whole or square covers

On the page of a system, press **LT** or **RT** to switch between square covers and whole ones, in the shape of that system's boxes: wide for Nintendo 64, tall for PSP. Uchii remembers it for each system. The home screen stays square.

The same choice is in **Settings > Emulated games > Systems**: pick the system, then **Covers on its page**.

**LB** and **RB** jump to the letter before or after.

## Where covers come from

They come from libretro, without a key, when you open a system. Its server sees the names of the games it is asked for. Turn this off with **Settings > Emulated games > Covers from libretro**. How far it is shows in [Activity](/docs/quick-settings/#activity).

With a [SteamGridDB key](/docs/accounts/), any game or system can have another cover, banner or logo: choose **More** on its tile, then **Change artwork**. If it finds the wrong game, [search by another name](/docs/home/#achievements-and-artwork).

## Display

Make a game sharper, change its shape, or let it look like on an old television. Open the [quick settings](/docs/quick-settings/#over-a-game) over the game and choose **Display**. Left and right change a value.

What stands on top changes while you play. What stands under **From the next start** shows when you start the game again.

| Emulator | While you play | From the next start |
|---|---|---|
| RetroArch | Screen effect | Shape, whole pixels only, and the resolution for PlayStation, Nintendo 64 and Dreamcast |
| PCSX2 | Resolution, shape, screen effect, flicker fix | |
| Dolphin | Resolution, shape | Smooth edges, screen effect |
| melonDS | Which screen comes first, and which one is large | Layout, resolution |
| Azahar | Layout, and which screen is large | Resolution, smoother textures |
| PPSSPP | Only in its own menu | Resolution, screen effect, smoother textures |
| Cemu | | Shape, scaling |

- **The first time**, some of these wait for the next start too, as the emulator only then gets the keys Uchii uses for them. In melonDS, choose a **Large screen** once before you can swap it while you play.
- **Resolution:** 1x is what the console had. Go higher for a sharper picture, and one lower again if the game slows down.
- **Use for** chooses whether your changes count for this game or for all games of its system. What you chose for one game counts for more.
- **Save and start again now** shows in RetroArch and PCSX2 when something waits. Uchii saves your place, starts the game with your changes and goes on there. This place is kept apart from your save slots and from the place where you last closed the game. If the game does not run well after it, choose **Close without saving**, and the next start goes to that last place. Dreamcast, Saturn and Sega CD games cannot start again like this.
- **Back to the usual settings** takes back what you chose for whatever **Use for** shows.
- **The emulator's own menu** is on this page too, with everything else it can do.

A game with a [border](#borders) gets its shape from that. In PCSX2, a game you gave settings of its own there keeps those, and has no Display page.

**On Windows**, a change shows when you close the panel. RetroArch's screen effect waits for the next start there. melonDS, Azahar and Cemu run with your own settings on Windows, so they have no Display page.

## Borders

Older games do not fill a wide screen, and the rest is black at first. To put a border there, choose **More** on the tile of a system or a game, then **Change artwork > Border**. A game has the border of its system until you choose one for it.

- **Drawn by Uchii**: handhelds, televisions and dots, made for the size of your screen.
- **By NyNy77 and Nosh01**, from [libretro's collection](https://github.com/libretro/overlay-borders). Uchii fetches them from GitHub when you open that page.

Borders work in RetroArch, for the systems up to the Dreamcast. DS, 3DS and arcade games have none, as their pictures come in too many shapes.

## Next

- [Quick settings](/docs/quick-settings/): what else opens over a game.
- [Controls](/docs/controls/): the buttons, and how to change them.
