---
title: Privacy
description: What Uchii reads, writes and fetches, and where your keys go.
order: 13
---

Uchii has no account, no ads and no tracking. It sends a report about a problem only if you say so. Here is everything it does with your data.

## What it reads

The files Steam, the Epic Games Launcher and Heroic keep on your device: your installed games, play time, achievements, artwork and screenshots. On Windows it also reads which games the Xbox app has installed. Of the Epic Games Launcher it opens only the list of games and their pictures. Nothing is read from Steam's or Epic's servers to find your games.

It also reads your ROM and BIOS folders, to find your [emulated games](/docs/emulated/). It never changes or deletes the files you put there.

## What it writes

- **In Steam's folders**: only Uchii's own cover, banner and logo for its shortcut, and never over art you chose yourself.
- **In Heroic's and the Epic Games Launcher's folders**: nothing.
- **In your ROM folders**: only games you download from [your own RomM server](/docs/romm/), in the folder of their system, with a list of the discs if a game has several. While one is on its way, its parts are in a hidden folder called `.uchii` there. Uchii never writes over a file that is there.
- **Its own folder**: settings, keys, saved art, trailers, logs, the saves of emulated games with copies of earlier ones, the last memory cards of PlayStation 2 from before Uchii changed them, and its own settings for each emulator, and a note of how long you play each game per day. Steam and Heroic only keep totals, and the Epic Games Launcher and the Xbox app nothing, so Uchii keeps this itself for the widgets Play time and Play calendar. It never leaves your device.

**What it deletes in your ROM folders**: only a game it downloaded itself, only when you choose **Remove download**, and only if the file has not changed since. Saves stay.

Its own folder is `~/.local/share/uchii` on Linux, or `%APPDATA%\uchii` on Windows.

## What it fetches

Uchii goes online only for these.

| When | From | What |
|---|---|---|
| A game's art is not on your device | Steam's image servers. For an Epic game, the address its launcher or Heroic keeps, on Epic's servers | Its cover, banner and logo, once. If there is none, Uchii remembers and does not ask again |
| You have a game from the Xbox app, on Windows | Microsoft's store | Where its pictures are, once, and then its cover and banner. Microsoft sees which game it is asked for |
| You have a Photo frame widget and no screenshots of your own | Steam's store | A few screenshots of one of your Steam games |
| You turned trailers on | Steam's store | One short trailer for the Steam game you stay on, about 6 MB. It keeps the newest 60 |
| You open a game's achievements | The addresses in Steam's own files | The pictures of its achievements |
| You added a SteamGridDB key | SteamGridDB | Covers, banners and logos |
| You added a RetroAchievements key | RetroAchievements | Your points, rank and recent games, about every half hour, and their pictures |
| You added a RetroAchievements key and end an emulated game | RetroAchievements | What you unlocked while it ran |
| You added a RetroAchievements key and open a system in **Your games** | RetroAchievements | The list of its games with achievements, once a month, and your progress. It learns which system you look at, not which games you have |
| You open a system of emulated games, choose **Find missing covers** or **Fetch covers again**, or have one of its games on the home screen, with **Covers from libretro** on | libretro's picture server | Covers for its games. The server sees the names of the games it is asked for |
| You connected your own RomM server | Your server, and nobody else | The list of its games, at the start and after a game, at most every half hour. Covers of the games on screen, and the games you download |
| You turned on **Keep saves on RomM** | Your server, and nobody else | The saves of your games in RetroArch and PCSX2, and your save states if you want: sent after a game, and fetched before one |
| You choose **Send to RomM** | Your server, and nobody else | The files of the games you chose, with their names. Uchii then asks RomM to look for new games |
| You open **Your saves** with **Keep saves on RomM** on | Your server, and nobody else | Which saves it has, when they were made and by which device. Nothing is sent or fetched for that |
| You start the first game of a system in RetroArch | libretro | The core that plays that system |
| You open **Change artwork > Border** | GitHub | The borders made by the community |
| You look at an emulator to install, also in the first setup, and when you install it | Flathub | Its size first, if Flathub is set up already, then the emulator. On Windows, winget fetches it from its makers |
| You choose **Look for a new version**, or turned on **Check by itself** | GitHub's public API | The number, the notes and the link of Uchii's latest release |

Trailers are off until you turn them on, in **Settings > Home screen**.

Uchii sends no statistics.

### New versions

Uchii does not look for a new version until you want it to. Both ways are in **Settings > Help and about**:

- **Look for a new version** asks once, when you choose it.
- **Check by itself** is **Off** at first. With **Every day**, **Every week** or **Every month** it asks at most once in that time: a minute or more after Uchii has started, when nobody is pressing anything, and never during a game. Without internet it waits a day before it tries again.

It asks `https://api.github.com/repos/spicybackend/uchii/releases/latest`, without an account. The request says that it comes from Uchii, and nothing about your device, your version or you. Like every website, GitHub sees your IP address.

Uchii keeps the answer and when it asked, to tell you about each version only once. It never downloads or installs a new version: [Update or remove](/docs/update-remove/) shows how you do that.

## Reports about problems

Nothing is sent unless you say so. If Uchii closed by itself, it asks the next time whether to send a report. You can also send one yourself, in **Settings > Help and about > Problems and reports**, and read all of it first.

- **What is in it**: the version, your device and its system, the controllers, and what went wrong, with the last lines of the log.
- **What is left out**: names of games, files and people, and web addresses.
- **Where it goes**: to [Sentry](https://sentry.io), where only Uchii's maker reads it. Uchii tells Sentry not to keep your IP address or look up where you are.
- **Always or never**: **Send one when Uchii breaks** in the same place sends them by itself. It is off until you turn it on.

## Your keys

- They stay on your device, in `accounts.cfg` in Uchii's own folder. On Linux, only you can read that file.
- Each key goes only to the service it is for: your SteamGridDB key to SteamGridDB, your RetroAchievements key to RetroAchievements, the key for your RomM server to that server.
- Uchii never sees your RomM password. Its key can look at your games and fetch them, and change nothing on the server. If you keep your saves there, it can read and write saves too. If you turn on **Send games to RomM**, it can also add games, and Uchii uses it for nothing else: it never changes, replaces or deletes a game there.
- When you connect a RomM server, it gets the model of your handheld, such as **Uchii on Legion Go**, so that you can tell your devices apart.
- They never go into Uchii's logs. RetroAchievements wants its key in the web address itself, so Uchii never writes web addresses into its logs at all.

## The page for your phone

To paste in a key, **Settings > Games and accounts** opens a small web page on Uchii itself, for devices on the same Wi-Fi. Your key goes straight from your phone to Uchii, not through the internet.

- It runs only while the Accounts screen shows.
- Its address has a random part that is new every time, so it cannot be guessed.

## Remove it all

[Update or remove](/docs/update-remove/#remove) shows how to delete Uchii together with everything it kept.
