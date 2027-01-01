---
title: Help and problems
description: Fixes for the problems people run into, where Uchii keeps its files, and how to report a bug.
order: 12
---

Something not right? Look for it below. If it is not here, [tell us about it](#report-a-problem).

## Uchii's art is missing in Steam

Steam only shows new library art after a restart.

1. Start Uchii from Steam once, then close it.
2. Restart Steam.

Uchii never replaces art you chose yourself, so if you set a picture for it before, yours stays. To set the art by hand, see [Add it to Steam](/docs/steam/#set-the-art-by-hand).

## No games show up

Uchii shows what is installed in Steam, and Epic games installed with the Epic Games Launcher or Heroic.

- **None of them is here yet**: open one of them once and sign in. Then choose **Settings > Games and accounts > Look for games again**.
- **No games installed yet**: install one in any of them, then choose **Look for games again**.
- **Your games are hidden**: turn their store on again in **Settings > Games and accounts**.
- **Emulated games are missing**: see [Where Uchii looks](/docs/emulated/#where-uchii-looks). A game may also wait under **Settings > Emulated games > Which system are these for?**

New games show up when you come back to Uchii. **Look for games again** says how many it found.

## A game did not start

Uchii waits a minute for a game from Steam, Epic or Heroic, and longer while it can see that it is still working. Then it says **did not start**. The store may be asking you something, such as to sign in or to accept terms, so open it once and look. Then choose **Try again** in [Activity](/docs/quick-settings/#activity).

If it says that the game **needs an update first**, the store downloads that before it starts the game.

## This device is full

Uchii could not save a picture or a setting. Free some space, then open [Activity](/docs/quick-settings/#activity) and choose **Try again** to fetch the covers that are missing.

## Windows warns about Uchii

Uchii is not signed, so Windows may stop it the first time. Choose **More info**, then **Run anyway**.

## Power mode is missing from quick settings

This is expected when Steam started Uchii: SteamOS Manager refuses power changes from programs that Steam started. See [Quick settings](/docs/quick-settings/#power-mode-is-missing).

## A game shows only a few achievements

Steam keeps only some of them on your device: the newest, and a few still to get. Uchii shows what is there. If a game shows none at all, open its page in Steam once.

## A key is not accepted

Uchii says this only when the service itself refused the key, not when you are offline. Open **Settings > Games and accounts** and check that you copied the whole key. For RetroAchievements you need both your user name and your Web API key. See [Accounts](/docs/accounts/).

## An emulated game does not start where I saved

Check that **Settings > Emulated games > Start at your last saved state** is on. It steps aside when the game itself has saved since, so that nothing newer is lost. Your state is still there: choose **Load state** in the quick settings. More in [Playing emulated games](/docs/emulated-play/#go-straight-back-to-where-you-were).

## The buttons on screen are not mine

Choose your controller in **Settings > Controls > Button icons**. If only A and B do the wrong thing, change **Confirm in Uchii with** there. **Reset controls** puts everything on that page back to how it was at first.

## Legion L and Legion R do not come back

Uchii puts your own button map back when it closes, and a small helper does it if Uchii stops by accident. If Steam's buttons still do not work as before, start Uchii again and close it from the menu with **Close Uchii**. That puts your map back.

## Where Uchii keeps its files

| | Linux | Windows |
|---|---|---|
| Everything | `~/.local/share/uchii` | `%APPDATA%\uchii` |
| Settings | `settings.cfg` | `settings.cfg` |
| Keys | `accounts.cfg` | `accounts.cfg` |
| Log | `logs/godot.log` | `logs\godot.log` |
| Log of quick settings over a game | `logs/panel.log` | |
| Saved art and trailers | `art` and `trailers` | `art` and `trailers` |
| Saves and states of emulated games | `saves` | `saves` |
| Older copies of saves | `earlier` | `earlier` |
| Older PlayStation 2 memory cards | `earlier_cards` | `earlier_cards` |

On Linux, Uchii itself is in `~/.local/lib/uchii`.

Before you delete anything here, see [how to keep your saves](/docs/update-remove/#remove).

## Report a problem

The quickest way is in Uchii itself:

1. Open **Settings > Help and about > Problems and reports > Report a problem**, and choose what it is about.
2. Read what it says. Names of games, files and people are left out.
3. Choose **Send**. You need no account. Or scan the code with your phone to open it on GitHub, where you can say more.

If Uchii closes by itself, it asks the next time whether to send a report. [Privacy](/docs/privacy/#reports-about-problems) says what is in one.

You can also open an issue on [GitHub](https://github.com/spicybackend/uchii/issues) yourself. It helps to include:

- your device, and its system (for example Bazzite, SteamOS or Windows)
- your Uchii version: a line near the top of the log says it, as in `Uchii 0.3.0`
- what you did, what you expected, and what happened instead
- the log file, from the table above

Uchii never writes your keys into its logs, but have a quick look before you share one, in case it holds anything else you would rather keep to yourself.

Tried Uchii on a device that is not on the [install list](/docs/install/#which-device)? Please say how it went, even if it all worked.
