---
title: Privacy
description: What Uchii reads, writes and fetches, and where your keys go.
order: 11
---

Uchii has no account, no ads and no tracking. Here is everything it does with your data.

## What it reads

The files Steam and Heroic keep on your device: your installed games, play time, achievements, artwork and screenshots. Nothing is read from Steam's or Epic's servers to find your games.

On Linux it also reads your ROM and BIOS folders, to find your [emulated games](/docs/emulated/). It never changes them.

## What it writes

- **In Steam's folders**: only Uchii's own cover, banner and logo for its shortcut, and never over art you chose yourself.
- **In Heroic's folders**: nothing.
- **Its own folder**: settings, keys, saved art, trailers, logs, the saves of emulated games and its own settings for each emulator, and a note of how long you play each game per day. Steam and Heroic only keep totals, so Uchii keeps this itself for the Play time widget.

Its own folder is `~/.local/share/uchii` on Linux, or `%APPDATA%\uchii` on Windows.

## What it fetches

Uchii goes online only for these.

| When | From | What |
|---|---|---|
| A game's art is not on your device | Steam's image servers. For an Epic game, the address Heroic keeps, on Epic's servers | Its cover, banner and logo, once. If there is none, Uchii remembers and does not ask again |
| You have a Photo frame widget and no screenshots of your own | Steam's store | A few screenshots of one of your Steam games |
| You turned trailers on | Steam's store | One short trailer for the Steam game you stay on, about 6 MB. It keeps the newest 60 |
| You open a game's achievements | The addresses in Steam's own files | The pictures of its achievements |
| You added a SteamGridDB key | SteamGridDB | Covers, banners and logos |
| You added a RetroAchievements key | RetroAchievements | Your points, rank and recent games, about every half hour, and their pictures |
| You open a system of emulated games, or have one of its games on the home screen, with **Covers from libretro** on | libretro's picture server | Covers for its games. The server sees the names of the games it is asked for |
| You start the first game of a system in RetroArch | libretro | The core that plays that system |
| You look at an emulator to install, and when you install it | Flathub | Its size first, then the emulator |

Trailers are off until you turn them on, in **Settings > Artwork**.

Uchii does not check for updates, and sends no statistics or crash reports anywhere.

## Your keys

- They stay on your device, in `accounts.cfg` in Uchii's own folder. On Linux, only you can read that file.
- Each key goes only to the service it is for: your SteamGridDB key to SteamGridDB, your RetroAchievements key to RetroAchievements.
- They never go into Uchii's logs. RetroAchievements wants its key in the web address itself, so Uchii never writes web addresses into its logs at all.

## The page for your phone

To paste in a key, **Settings > Accounts** opens a small web page on Uchii itself, for devices on the same Wi-Fi. Your key goes straight from your phone to Uchii, not through the internet.

- It runs only while the Accounts screen shows.
- Its address has a random part that is new every time, so it cannot be guessed.

## Remove it all

[Update or remove](/docs/update-remove/#remove) shows how to delete Uchii together with everything it kept.
