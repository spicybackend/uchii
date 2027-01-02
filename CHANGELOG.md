# Changelog

What changed for players, newest first. Versions follow [Semantic Versioning](https://semver.org).
How to write and release: [AGENTS.md](AGENTS.md#changelog-and-releases).

## Unreleased

## 0.10.0 - 2027-01-02

### Changed

- Quick settings, its **Display** page and **Activity** slide in from the right and use the whole height of the screen. The rows are taller, the list scrolls when it is long, and the button hints stay at the bottom of the panel where you can read them.
- On a handheld in Game Mode, quick settings over a game open almost at once instead of after about a second. Uchii keeps them ready while you play, which takes about 150 MB of memory.

### Fixed

- In Steam's Desktop Mode, **Menu** or **B** on the controller no longer ends a game in RetroArch or Dolphin. Steam sends Escape for them there, so that key does not close these two any more while a controller is connected.

## 0.9.1 - 2027-01-02

Uchii now helps you set it up the first time you open it. It finds your games first, then shows what is missing, and you can skip it at any point.

### Added

- A first setup goes with new players step by step: your games, missing emulators, the look, the buttons and your accounts. It never shows by itself if you used Uchii before.
- **Set up Uchii again** in **Settings > Help and about** shows how everything is now. Change one part, go through all of it, or start fresh.
- **Start fresh** puts your choices back to how they were at first. Your games, saves and emulators always stay, and your home screen, folders and accounts only go if you tick them.
- Choose which button opens quick settings in **Settings > Controls > Uchii button**, or in the first setup. On a handheld you can pick either button beside the screen, **View** or **Menu**, and the page shows what the others do then.
- On Linux you can also press the button you want, such as one on the back of your handheld or an extra one on a controller. Uchii says at once whether it can be used. Each kind of controller can have its own.
- The Steam Deck, MSI Claw, ZOTAC ZONE and Acer Predator Atlas 8 have their own drawing and button names.
- Missing emulators can be installed together with one press, one after the other, while you go on.
- Uchii finds the ROM and BIOS folders you chose in EmuDeck, RetroDECK or ES-DE, and RetroBat's on Windows.
- A folder named bios beside your ROM folder is found by itself.
- The quick settings over a Wii U game can swap between the TV and the GamePad screen, and open Cemu's own menu. Cemu itself has no save states.

### Changed

- One setting for the Uchii button takes the place of swapping the Legion buttons, **Open quick settings over a game** and the button to hold for shortcuts. What you chose before is carried over.
- The buttons of the Legion Go are called **Legion L** and **Legion R**, as Lenovo does.
- **Stop** in Activity stops all emulators that wait to be installed, not only the one now.
- Quick settings open a little sooner over a game on Linux.
- Uchii adds Flathub only when you install an emulator. Until then it cannot show the size.

### Fixed

- If you remove your RomM server and connect the same one again, the saves and games that waited are still sent.
- A save from a game that was running while you turned off **Keep saves on RomM** or removed the server is sent once both are back.
- Checking a key that works no longer interrupts a save on its way, and no longer loads your RomM games again.
- A save on its way to your RomM server is never sent to another one you connect at that moment.
- If a new key cannot be saved, Uchii says so and keeps the one from before.
- A ROM or BIOS folder you took off the list stays out with everything in it, also when it is inside another folder on the list or a link leads there.
- **Downloads go to** in the settings always names the folder they really go to.
- The settings for emulated games no longer stand still while a slow drive answers.
- Uchii asks about a crash at a later start too if it was closed before you saw the question.
- **Close game**, saving, loading and pausing now always go to the game you see, also when an emulated game still runs behind it.
- On Windows, **Close game** no longer asks Windows itself to shut down when only the desktop is in front.
- The buttons of your handheld are only changed when Uchii can be sure to put them back, also if it crashes.
- Play time is right when an emulated game still runs behind another game, and downloads wait until you are done playing.
- **Send and fetch now** says which saves are not up to date and what to do, for example when PCSX2 is open or the memory card is full.
- **Decide later** no longer lets a new save answer the question about two saves.
- A PlayStation 2 save you delete from the memory card stays on your server until you start that game.
- On Windows, your last place in a game is no longer lost when another program holds the new one for a moment.
- **Save and close** goes back to the right place, also if the clock was ahead when you saved in a slot.
- Going back to an earlier save from another core no longer removes the save you have.
- Removing Uchii with `--all` keeps your older memory cards too, and it says which saves are left and where.
- The guide now says where your saves are on Windows, so that you do not delete them with the settings.
- On Debian and Ubuntu, Uchii no longer stands still now and then when you close it.
- The rows in quick settings no longer jump when the ring goes over **Volume** and **Brightness**.
- A newly installed game no longer takes the place of a console on the home screen.
- Heroic and Epic games on a card that is ready late now show up by themselves.
- Downloads wait for the card you chose, and no longer go to another drive while it is out.
- Waiting downloads are kept when another program holds Uchii's keys at the start.
- When several games could not be sent or downloaded, Activity counts all of them, and **Try again** takes all of them.
- Activity no longer slows Uchii down with thousands of downloads or uploads.
- The play calendar no longer counts old hours again after a file could not be read, or when you change your Steam account.
- In Game Mode you can now scroll menus, Activity and other long pages with a finger.
- Your own speed, picture and overlay settings in an emulator come back even if the drive was full, or another program held them, for a while.
- Uchii no longer hangs now and then when you close it.

## 0.8.1 - 2027-01-02

### Fixed

- A PlayStation 2 memory card that Windows could not put back in its place now comes back by itself, also if version 0.8.0 left it like that.
- A game no longer starts without its save or memory card when another program holds it. You can try again or start without it.
- Going on with another version of PCSX2 no longer replaces a later place on your RomM server with an older one, and Uchii tells you why it cannot use it.
- If you choose another memory card in PCSX2, Uchii asks before an old save replaces a newer one.
- PlayStation 2 games with a memory card of their own in PCSX2 now say that their saves stay on this device.
- A save or memory card that cannot be read for a moment is no longer taken for a missing one.
- PlayStation 2 games with several save folders, or with very many files, no longer have trouble getting their save.
- A memory card that another app sent for several games now works for each of them.
- A save you made after going back to an earlier one is no longer removed when the drive was full.
- Going back to the oldest of your earlier saves works now, and no longer deletes it.
- If you turn on **Save states too** later, Uchii asks before your save takes the place of one with a state from another device.
- A save from another device is no longer skipped after the drive was full.
- Your last place in a game is kept when the clock is set back while you play.
- Earlier saves keep your last place in the game too when **Save states too** is off.
- Games with characters such as `$` in their name go on at the state from your other device, and a file name can no longer run a command.
- A full drive no longer wipes the settings of your emulators, and neither does another program that holds them for a moment.
- On a full drive the buttons beside the screen no longer stay Uchii's after you close it.
- A large download that goes on no longer stops and starts over when the drive has room for the rest.
- A download that goes on after Uchii was closed shows its progress again.
- A download no longer starts over when your server restarts in the middle of it.
- Pulling out the card during a download no longer freezes Uchii on Windows. Once the card is back, choose the game again and it goes on where it was.
- Going back while Uchii fetches what a game needs no longer freezes it when the connection is stuck.
- Shortcuts for saving, loading and fast forward keep working after you look at Uchii and go back to the game.
- Every tap counts in settings and on the pages of systems, also when your finger moves a little.
- On Windows, your settings, keys and play times no longer get lost when Uchii ends, or a virus scanner steps in, while they are being saved.
- On Windows, the time your device sleeps no longer counts as play time.
- On Windows, **Close game** now says which window it closes before you confirm.
- **Close game** only closes the game that was there when you opened the quick settings, and nothing if it has already ended.
- A RetroArch game no longer starts with the save folder of the game before it when its settings cannot be written, as on a full drive. Uchii says so instead.
- Going on with a download only needs room for the part that is still missing.
- An update on a full drive now says that it did not work, and your old Uchii stays as it was.
- The **Licences** page now also shows the licences of everything inside FFmpeg and Godot.

## 0.8.0 - 2027-01-01

### Added

- Any controller can open the quick settings over a game you started from Uchii: hold **View** and **Menu** for about half a second. In **Settings > Controls > Open quick settings over a game** you can choose the Xbox button instead, or both. A short press of it still belongs to Steam or Windows. Your handheld's own buttons and connected controllers each have a choice, and it works on a Linux desktop as well.
- An emulated game can pause while the quick settings are open over it, and goes on when you close them. Turn on **Settings > Emulated games > Pause while quick settings are open**, then start a game. It works in RetroArch, PCSX2, Dolphin, PPSSPP, melonDS and Azahar, and on Windows in the first four. A game you paused yourself stays paused, except in RetroArch on Windows.
- **Keep saves on RomM** works for PlayStation 2 games in PCSX2 too. Uchii takes only the one game's save off the memory card, and puts one from another device back without changing the saves of your other games. It keeps the card from before, and never touches a card while PCSX2 runs.
- With **Save states too**, a PlayStation 2 game goes on right where you closed it, on another device as well. Both devices need about the same version of PCSX2.
- **Your saves** shows which PlayStation 2 games have a save on the memory card, when it was made and how large it is.

### Changed

- Switch games can go to your RomM server too, and those on it are in **Settings > Games and accounts > Games on your server** to download. To play them you still need an emulator you installed yourself.
- When you send many games to RomM, the status bar shows one progress for all of them, such as "48 of 137", instead of a new one for each game, as it does for downloads. For both, open **Activity** and press **A** on that line to see which game is on its way, how far it is and what comes next, or to stop them all.
- When you hold the quick settings button and press **RT**, **X** or **Y** to fast forward, save or load, RetroArch and Dolphin now keep that second button from the game. Let go of it first: the game gets a button that is still down after that. PlayStation 2 and DS games in PCSX2 and melonDS still react to it, and **Save state** and **Load state** in the settings say so.

### Fixed

- **Your saves** no longer says that a save is not kept on your server when an older one is still there. It now says **Not sent to your server**.
- After a restart, games on a memory card show up on the home screen by themselves as soon as the card is ready. Before, emulated games could be missing until you looked for them again in the settings. A card you put in while Uchii is open is noticed too.
- **LB** and **RB** work as L and R in PSP games on Linux, and to fast forward them.
- The battery at the top right shows within about two seconds that you plugged the charger in or pulled it out. It could take ten seconds, and longer on Windows.
- With the charger in and the battery full, or held at a limit such as 80%, a plug now shows beside the percentage. The **Battery** widget says **plugged in**.
- The quick settings over a game show the battery level on Windows too.
- When you send several games to RomM, the count goes up with each one instead of staying at "1 of 137", and a game you stop is no longer counted as sent.

## 0.7.0 - 2027-01-01

### Added

- **Display** in the quick settings over an emulated game changes its picture: resolution, shape, screen effects such as **Scanlines** or **Old TV**, and the two screens of DS and 3DS games. Each emulator shows what it can do, and what changes right away stands on top.
- Choose there whether a change is for this game or for all games of its system. **Back to the usual settings** takes it back. If you never open the page, your games look as before.
- In RetroArch and PCSX2, **Save and start again now** on that page brings in what else you changed, and goes on where you were. That has a place of its own: your save slots and the place from when you last closed the game stay. If the game does not run well after it, choose **Close without saving**, and it starts at that last place the next time.
- **Restart game** in the quick settings is there for every emulated game now, not only in RetroArch. It starts from the beginning, and your saves, your slots and your place from last time stay.
- Put games from this device on your RomM server: open a game's menu and choose **Send to RomM**. With **Keep saves on RomM**, its save goes along, so you can go on with the game on another device. It needs RomM 5.5 or newer, and Uchii asks you to connect your server once more.
- **Settings > Games and accounts > Games to send** lists what your server does not have yet. Open one to send it, or send all of them at once with **All of these**. **Your games** has both too, with the new filter **Not on your server**.
- A game of several discs or tracks goes to your server as one game.
- Sending waits while you play, and goes on where it was after a lost connection or a restart. Your own files stay as they are, and nothing on your server is replaced.

### Changed

- The row for the emulator's own menu, such as **RetroArch menu**, is on the new **Display** page now, one press further in.

### Fixed

- After the handheld slept, PlayStation 2 games could ignore the controller and look frozen, also when you loaded a save state. Steam had given the controller another number. PCSX2 now listens to it whichever number it has. Your saves were not damaged.

## 0.6.0 - 2026-12-31

### Added

- **Settings > Emulated games > Your games** lists every ROM by system, with its size, play time, cover and the emulator that starts it.
- **Settings > Games and accounts > Games on your server** lists every game on your RomM server that Uchii can use, and whether it is on this device already. Open one to download it.
- **Settings > Games and accounts > Your store games** lists your installed games by store, with play time, achievements and which artwork is missing.
- **Settings > Emulated games > Your saves** lists what each game has saved, by system: its own save, the place kept when you closed it, the slots you used and earlier saves. The list only shows them, and changes nothing.
- With **Keep saves on RomM**, **Your saves** also shows what your server has, from which device, and whether both are the same. You can show only the games with **Two saves to choose from**, or those that are **Newer on your server**.
- When a save is not kept on your server, **Your saves** says why.
- The lists of games have a search, and a filter such as **No cover**, **Not here** or **Never played**.
- Get covers for many games at once: **All of these** in a list has **Find missing covers** and **Fetch covers again**. A picture you chose yourself always stays.
- Download many games from your RomM server at once with **Download these**. Uchii first shows how many there are, how large they are together and how much space is free.
- Choose which messages Uchii shows, in **Settings > Sounds and messages**: for new games, covers, downloads, saves, emulators, achievements and new versions each **All**, **Only problems** or **Off**. What only you can solve, such as choosing between two saves, always shows, and **Activity** keeps everything.
- The small ring for what Uchii does by itself can be turned off there too.
- **Settings > Achievements** sets which achievement pop-ups RetroArch, PCSX2, PPSSPP and Dolphin show over a game: unlocked ones, progress and challenges, leaderboards, and the sound. Until you choose something, each emulator stays as it is.
- The same page shows whether each of these emulators is signed in to RetroAchievements and how to do that step by step, and tells you when hardcore mode keeps your saved places from loading.
- With a RetroAchievements key, Uchii tells you after an emulated game what you unlocked in it.
- With a RetroAchievements key, the list of your emulated games shows how many achievements each game has and how many you have earned. Games are found by name.
- Choose when Uchii turns dark and light by itself. With **Light and dark** on **Follows the time**, **Settings > Look** now has **Dark from** and **Light from**, in steps of half an hour.

### Fixed

- A sign-in page on a hotel's or train's Wi-Fi is no longer kept as the artwork of a game.

## 0.5.1 - 2026-12-31

### Fixed

- With **Keep saves on RomM**, Uchii now tells you when a save was sent to your server, and **Activity** keeps a line for each game. Before, only the last one was listed there, without a message.
- When your RomM server cannot be reached, Uchii now says so after every game whose save has to wait, and when you open Uchii while one still waits. Before, it said so only the first time.
- With **Keep saves on RomM**, a save that had to wait for your server now goes within a minute after the server is back, while Uchii is open. Before, it waited until you ended another game or restarted Uchii.

## 0.5.0 - 2026-12-31

### Added

- When you close a game in RetroArch or PCSX2 you can choose: **Save and close** keeps your place, **Close without saving** leaves the one from before. Both are in the quick settings, in Uchii's menu, and where you start another game.
- PlayStation 2 games in PCSX2 save your place when you close them, on Linux and Windows, and go on there the next time. If the game itself has saved since on its memory card, it starts as usual, so nothing is lost.
- Choose the controller for Wii games in Dolphin: Wii Remote and Nunchuk, Wii Remote sideways, Classic Controller or GameCube controller. **Settings > Controls > Wii controller** is for all of them, and **Wii controller** in a game's menu for that one.
- If a Wii game shows 1 and 2 on screen, try **Wii Remote sideways**: jump and run are under one thumb, and both the left stick and the D-pad steer.
- The same page shows what each of your buttons does on the Wii. Choose one and press another button to change it. Changes to the GameCube controller count in GameCube games too.
- On Windows, the quick settings over an emulated game now save and load states, fast forward and open the emulator's menu, as far as the emulator can.
- On Windows, Uchii saves where you are when you close a game in RetroArch, and **Start at your last saved state** goes back there.
- On Windows, holding one button and pressing another saves and loads in emulated games too. Turn it on in **Settings > Controls > Shortcuts in emulated games**.

### Changed

- **Start at your last saved state** is on now, so a game in RetroArch or PCSX2 goes on where you left it. If you never touched this setting, it turns on with this version. If you turned it off yourself, it stays off. It is in **Settings > Emulated games**.
- The setting **Save when you close a game** is gone, as you choose each time. Where nobody can ask you, your place is always saved: when you close Uchii, leave inside the emulator, or end it from Steam. Your save slots stay as they are.
- In emulators that cannot save your place, **Close game** now says what you can do first, such as **Save state**.

### Fixed

- Closing a PlayStation 2 game right after it saved no longer stops at PCSX2's warning about the memory card. Uchii waits a few seconds until the card is written.
- On Windows, an Xbox controller now works in GameCube, Wii and PSP games with Uchii's settings. Settings that 0.4.0 wrote wrongly are put right when you start a game.
- On Windows, Uchii no longer writes the same section twice into the settings of an emulator.
- On Windows, Dolphin's picture no longer goes black when the quick settings open over it.
- On Windows, holding **View** for fast forward in RetroArch no longer listens to **Menu** instead.
- The first save in a RetroArch game no longer goes by the slot RetroArch remembered from last time. For this, RetroArch no longer counts play time itself when it runs with Uchii's settings. Uchii still does.

## 0.4.0 - 2026-12-30

### Added

- See when you played: the new widget **Play calendar** has a square for each day, in your accent colour, and stronger the longer you played. **Time shown** in its menu goes from a month to a year. It starts with the days Uchii has noted since you first opened it, as Steam only keeps totals.
- Widgets can be **Extra wide** now, four tiles in a row. Play calendar uses it to show a whole year in one strip.
- Uchii saves where you are when you close a game in RetroArch: from the quick settings, from Uchii's menu, by starting another game or in RetroArch itself. It has a place of its own, so your save slots stay as they are. **Settings > Emulated games > Save when you close a game** turns it off.
- **Start at your last saved state** now also goes back to where you were when you closed the game, if that is newer. If the game itself has saved since, it still starts as usual, so nothing is lost.
- Load it by hand too: over a game in RetroArch, go left from the first **Save slot** in the quick settings to **When you closed it**.
- Hide the games of Steam, Epic Games or Heroic: each has a switch in **Settings > Games and accounts**, with the number of its games. They come back to the same places when you turn it on again.
- **Settings > Help and about > Look for a new version** tells you whether there is a newer Uchii, what is new in it and how to get it. **Check by itself** looks every day, week or month, and is off until you choose it. Uchii never installs anything by itself.
- **Settings > Look > Clock** shows the time in 24 hours.
- **Reset look** and **Reset all settings** put your choices back to how they were at first, after asking you. Your games, home screen, accounts, folders, saves and artwork stay.
- **Settings > Help and about** has the version of Uchii, a code that leads to the guides, and the licences.
- The menu of the RetroAchievements widget leads to where you add your key.
- Connect your own [RomM](https://romm.app) server in **Settings > Games and accounts** by scanning a code. Uchii never sees your password, and can only look at your games and fetch them. [The guide](https://uchii.spicybackend.dev/docs/romm/) shows how, and how to set up a server.
- The games on your RomM server stand among the others on the page of their system, with a small cloud on the cover, and search finds them. Hide them with **Games on your RomM server** in **Settings > Emulated games**.
- Download a game from your RomM server and play it like any other. A download waits while you play, and goes on where it was after a lost connection, sleep or a restart. **Downloads go to** in **Settings > Emulated games** chooses the folder.
- **Remove download** in a game's menu frees its space again. Your saves stay, and Uchii only ever removes files it downloaded itself and that have not changed since.
- Go on with a game on another device: **Keep saves on RomM** in **Settings > Games and accounts** sends the save of a game in RetroArch to your own RomM server after you play, and fetches a newer one before you start. It is off at first, needs RomM 5.5, and asks you to connect your server once more.
- Your save states go along if you want, so **Start at your last saved state** works on your other device too.
- When you played on two devices without the server in between, Uchii asks which save you want, and keeps the other one, here and on your server.
- **Saves** in a game's menu leads to **Earlier saves**: what was there before another save took its place. Go back to one whenever you like.
- A game of several discs that you download shows once, and you can change the disc while you play.
- A mouse or trackpad now moves a friendly gloved hand, which glows in your accent colour. It hides when you go on with a finger, the controller or the keyboard.
- The ring now follows the mouse or trackpad everywhere, so one click is enough to play, open or choose. The wheel scrolls the home screen, the page of a system and the settings.
- The right stick moves too, just like the left one, so one hand is enough to browse and choose.
- Use a keyboard, and the hints show its keys instead of the controller's buttons: **Enter**, **Esc**, **F2** and so on. The next press on the controller brings the buttons back.
- On Windows, **Ctrl + Alt + F1** opens Uchii's quick settings over a game you started from Uchii. Change the volume or close the game there, with the controller or the keyboard.
- On a Windows handheld, its extra buttons open Uchii's menu and quick settings, and the right one opens the quick settings over a game too. This is new and only tried with simulated buttons of a ROG Ally: tell us how it goes on yours.
- On Windows, the quick settings now change the volume, the brightness of a built-in screen and the power mode, and put the computer to sleep. The battery shows there too.
- On Windows, games from the Xbox app show up beside your Steam and Epic games, with their covers, and Uchii counts how long you play them.
- Emulated games now work on Windows too. Uchii finds your ROMs and emulators, installs most emulators for you, and starts and quits the games. Azahar, Cemu and melonDS start with the settings you made in them.
- Go straight to Uchii: turn on **Settings > Home screen > Open Uchii when Game Mode starts**, and Steam opens it for you each time. It is off at first.
- **Settings > Controls > Buttons on your Legion Go** shows your own handheld with its special buttons, and what each one opens in Uchii and in games. Press one, and it lights up. Go to **As built** or **Swapped** to see what it would change before you choose it. The Legion Go 2, Legion Go S, ROG Ally and ROG Xbox Ally have their own drawing too, and other handhelds a plain one.
- **Settings > Controls > Reset controls** puts all controls back to how they were at first, after asking you. **Reset these buttons** does the same for the buttons on your handheld alone.
- Save and load a state of an emulated game with two buttons: hold the button that opens the quick settings over a game, and press X to save or Y to load. On a Legion Go that is the right Legion button, or Menu when they are swapped. It uses the slot that the quick settings show, and works in RetroArch, Dolphin and melonDS. PCSX2 has a slot of its own, and there it is not tried yet. It is on where the quick settings open over games. Where you hold View or Menu, turn it on in **Settings > Controls > Shortcuts in emulated games**.
- **Settings > Controls > Shortcuts in emulated games** has the buttons for fast forward, saving and loading. Set them by pressing them, or turn each one off. A and B can be the second one for fast forward now too.
- **Undo load** in the quick settings takes you back to where you were before you loaded a state, in Dolphin and melonDS. RetroArch has the same in its own menu, under **Save States**.
- Saving in a slot that is not empty keeps the state that was there before, once, in case you did not mean to.
- Over an emulated game, the quick settings say which buttons fast forward, save and load.
- Choose how fast fast forward is, from 1.25x to 3x: **Settings > Controls > Shortcuts in emulated games > Fast forward > Speed**. It works in RetroArch, PCSX2, PPSSPP and melonDS, from the next time you start a game. At first it stays on **Fastest**.
- When a game from Steam, Epic or Heroic does not start, Uchii says so, with **Try again** in **Activity**. If the game only needs an update first, it says that instead.
- Games you installed, and ROMs you added, show up when you come back to Uchii, without looking for them yourself.
- **Settings > Games and accounts > Look for games again** says that it looks, and what it found: how many new games, or that there are none. Adding a folder with ROMs does the same.
- Change what you said about a folder of ROMs, also that they are not games: **Settings > Emulated games > Your answers about folders**.
- Uchii tells you when SteamGridDB or RetroAchievements does not accept your key any more, when there is no internet for new covers, and when your device is full.

### Changed

- **Close game** now says that it saves your place first, where it can. Where it cannot, it still warns you that unsaved progress is lost.
- **Close Uchii** with a game open in RetroArch now saves and closes that game first. Before, it went on running without Uchii.
- **Settings** is a page of its own now, with groups on the left and their rows on the right. Values change where they are, with left and right, and a line below says what each row does. LB and RB go to the next group. A number shows where something waits for you, and Uchii remembers where you were.
- On the page of a system, the Menu button opens Uchii's menu, as everywhere else. What the system still needs is on Y there.
- Uchii has a new icon: the smiling house in blue on a white tile, with the blue ring of the home screen around it. Its cover and banner in Steam match too: start Uchii once after the update, then restart Steam.
- **Activity** has three parts: what needs you, what goes on now, and what happened earlier and when. Each row names what you can do there: answer a question, fix a key, stop, try again, or go to the new games.
- The status bar only uses words for what you started yourself. What Uchii does on its own shows as a small ring, and good news waits until you can see it.
- Where Uchii's quick settings open over games, you now fast forward with that button and RT: the right Legion button, or Menu when they are swapped. A short press still opens the quick settings. Everywhere else it stays View and RT, and buttons you chose yourself stay as they are.
- **Settings > Controls** is shorter: what the Legion or system buttons open, and swapping them with View and Menu, are now on the page **Buttons on your Legion Go**. Your choices stay as they are.
- On a ROG Ally or ROG Xbox Ally, Uchii calls the extra buttons by their own names, such as **Command Center** and **Armoury Crate**. On a Legion Go S they are system buttons, as some have Steam's signs on them.

### Fixed

- The Play time widget goes on to the new day at midnight, also when nothing else changes.
- A clock that is wrong for a moment no longer makes Uchii forget on which days you played.
- A quick press right after Uchii was busy no longer counts as holding the button, or moves two tiles.
- The orange dot beside the clock sits level with it again.
- With all rows shown over an emulated game, the quick settings no longer reach into the button hints below.
- **Close Uchii** no longer leaves Uchii hanging on a handheld with extra buttons, and those buttons are Steam's again right away.
- A quick tap or click no longer opens the menu of a game while Uchii is busy loading pictures, or when it brings its window to the front.
- Turning the wheel while a game starts no longer sends you back to the home screen.
- Changing to another kind of controller no longer starts the trailer on the home screen again.
- With a keyboard, **Enter** now chooses the result you are on when you search SteamGridDB, and the **+** key works on every keyboard, beside the numbers too.
- A game whose cover was fetched before no longer shows only its name after Uchii starts again.
- On Windows, a picture you chose yourself for a game in Heroic shows in Uchii too.
- Fetching a RetroArch core for more than a minute no longer sends you back to the home screen, with the game opening by itself later.
- A full device no longer leaves empty covers and pictures behind. Uchii fetches those from before again.
- The RetroAchievements widget no longer asks you to add an account you have already added.
- An empty home screen no longer says that there are no games while Uchii is still looking for your ROMs.
- **Try again** for an emulator that was not installed no longer disappears without doing anything while another one installs.
- A finger that moves across a tile without scrolling no longer opens its menu, or starts the game when you let go.
- Dolphin no longer tells Discord which GameCube or Wii game you play. The other emulators already kept that to themselves. If you want it, turn it on in Dolphin.
- If the buttons of your handheld cannot be set, Uchii says so instead of showing what they should do, and keeps trying. It also finds them when they are ready only after Uchii has started.
- With another controller connected, the page about the buttons on your handheld no longer shows them as if they were not swapped.
- With the Legion buttons swapped, the hint for Uchii's menu shows the button that really opens it. With another controller connected, which the swap does not change, the names are those of that controller.

## 0.3.0 - 2026-12-30

Uchii brings in games from Epic's own launcher, keeps your place in emulated games, and shows their covers in the shape of the real boxes. [The guides](https://uchii.spicybackend.dev/docs/) cover all of it.

### Added

- Games you installed with the Epic Games Launcher show up too, not only those from Heroic. Uchii starts them through that launcher, on Linux and, not tried yet, on Windows. A game that is in both shows once and starts in Heroic.
- Epic's launcher does not say how long you played, so Uchii counts the time for games you start from it.
- Borders around older games, such as a handheld's shell or an old television. Choose one for a system or a single game under **Change artwork > Border**. Uchii draws its own to fit your screen, and shows more made by NyNy77 and Nosh01.
- Under **Change artwork**, the picture you choose shows a loader until it is here.
- Search SteamGridDB by any name under **Change artwork**, for when it finds the wrong game or none.
- Go up from the top row to the status bar, and open **Activity** there with the controller.
- Over an emulated game, the quick settings show what the emulator can do: save and load a state, in a slot you choose, or open its own menu. In RetroArch they also fast forward and restart the game.
- Emulated games in RetroArch can start right where you saved a state. Turn on **Start at your last saved state** in **Settings > Emulated games**. If the game itself has saved since, it starts as usual, so nothing newer is lost.
- See covers whole, in the shape of the system's boxes: a wide one for Nintendo 64, a tall one for PSP. Press **LT** or **RT** on the page of a system to switch between those and square ones. Uchii remembers it for each system.
- Two buttons together speed up an emulated game: hold **View** and **RT**. Choose other buttons, or on and off instead of holding, in **Settings > Controls**. On a Legion Go the right Legion button works for it too.
- Report a problem from **Settings > Problems and reports**. You read all of it before you send it, and can also open it on GitHub with your phone. If Uchii ever closes by itself, it asks whether to send one. It sends nothing unless you say so.
- The buttons on screen look like those of your controller: Xbox, PlayStation, Nintendo or Steam Deck. Uchii follows the one you use, or choose one in **Settings > Controls > Button icons**. **In colour** there gives them the colours of the real ones.

### Changed

- On the page of a system, **LB** and **RB** now go to the letter before or after, as **LT** and **RT** change the covers there.
- The home screen rolls on for a moment when you flick it with a finger. Touch it to stop it.
- Steam's menus are in the quick settings only over games from Steam. In others the Steam button still opens them.

### Fixed

- Long names on a system's page end in … instead of running into the next game.

## 0.2.0 - 2026-12-29

Uchii now plays your ROMs. It finds them, installs the emulator if you have none, and goes straight into the game. That part is for Linux only for now, and [the guide](https://github.com/spicybackend/uchii/blob/main/docs/emulation.md) shows how to set it up. The status bar also tells you what Uchii is working on.

### Added

- Your ROMs: Uchii finds them in the home folder and on cards and drives, tidy or not, and you can add any folder in **Settings > Emulated games**.
- Each system with games has a tile that opens a page with all of them. Search finds them too, and any game can be put on the home screen.
- Picking a ROM game goes straight into it, full screen and with your controller, in RetroArch, PPSSPP, PCSX2, Dolphin, Azahar, Cemu or melonDS if they are installed.
- Install an emulator from **Settings > Emulated games > Emulators** or from a system's page, without a password. You see the size and how far it is, and can stop it.
- Add an emulator you installed yourself for any system, and change the command it starts with.
- Choose another emulator or core for one game or a whole system.
- Uchii recognises BIOS files by what is in them, and says for each system what is still missing.
- Uchii keeps settings of its own for each emulator and leaves yours alone. An emulator you used before starts with your settings, so your saves are there.
- Saves of ROM games stay in one folder for each system, also when a game or emulator is removed.
- Choose a cover, banner and logo for a system too, from SteamGridDB with your key: **More > Change artwork**.
- Covers for ROM games, fetched from libretro without a key when you open a system. Turn it off in **Settings > Emulated games**.
- See what Uchii is doing: the status bar grows to tell you when it fetches covers or installs an emulator, and how far it is. Tiles show which cover is on its way. **Activity** in the quick settings lists it all, to stop it or try again.
- Close game, in the quick settings over a game. It works for any game, asks once more, and lets the game save first if it can. If a ROM game still runs while you are in Uchii, its menu can quit it too.
- Hold X on a game or widget to pick it up and move it. Hold A, a finger or the mouse to open its menu. After **Move** there, you can also drag it to its place.
- Games can stay sorted by last played, install date, name or play time, in either direction. Your own order is kept for when you go back to it, and moving a game carries on from the order you see.

### Changed

- Something you move trades places with each thing it passes, widgets too, and slides there instead of jumping.
- Close the gaps is now Fill the empty spaces, and brings widgets that are far away closer too.
- In the quick settings, Steam's own menus are at the bottom, apart from the rest.
- Choosing an accent colour goes round: left from the first colour is the last, and right from the last is the first.
- The accent colours Blue and Green are gone, as Pool blue and Garden lime are so close to them. If you used one, you now have the other.

### Fixed

- The ring round the chosen tile glows in Lamp amber and Garden lime too.
- The brightness slider in the quick settings starts at the right place every time.
- Scrolling by touch or mouse is as smooth as with the controller. It ran at 30 frames a second after a short pause.
- Turning Sounds on now makes a sound, and turning them off no longer does.

## 0.1.0 - 2026-12-29

The first version of Uchii, a cosy home for your games on handheld PCs.

### Added

- A home screen with your installed Steam games, and Epic games installed through Heroic.
- Tiles stay where you put them. Sorting happens only when you ask, and can be undone.
- Widgets: Continue playing, Most played, Play time, Clock and more, in several sizes.
- Light and dark, with nine accent colours or one you mix yourself.
- Quick settings for volume, brightness and more. On handhelds with InputPlumber they also open over a game.
- Search, achievements, and covers from SteamGridDB with your own key.
- RetroAchievements points and progress, with your own key.
- Trailers on the home screen. They are off at first, because they use more power.
- Uchii's own cover, banner and logo in your Steam library.

### Known issues

- The Windows version has not been tried on a real Windows computer yet.
