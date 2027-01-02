# Uchii (name may change)

## Brief (Jordane)
- Cosy, console-style game launcher for x86 handhelds. Windows and Linux (SteamOS, Bazzite).
- Look and features start from Cocoon and iiSU on Android; feel of the Wii and 3DS.
- Lists installed games from Steam, Epic and other stores found on the PC, plus emulated games from a ROMs folder.
- Scrapes artwork. Dark mode, and room for other themes.
- Target devices: ROG Ally X and Legion Go class. Jordane owns an **original Legion Go** (test device).
- **Single screen only.** No dual-screen support for now (maybe later).

## Design canvas
- Legion Go: 8.8", 2560x1600, 16:10 -> design at 1280x800, 2x.
- ROG Ally X: 7", 1920x1080, 16:9 -> 1280x720, 1.5x.
- Controller first; touch must also work.

## Done
- Research and rivals: docs/research.md
- Three directions in design/concepts.pen: A Channels, B Pocket, C Room (recommended). PNGs in design/exports (not committed: they contain game art).

## Decided (Jordane, 29 December 2026)
- Name: Uchii for now.
- Main look: B Pocket. A Channels as another theme. C Room maybe later.
- So a theme must be able to change the whole layout, not only colours.

- Build our own app, not a Heronite theme or fork.
- First: controller support and Steam games, on his Legion Go (Bazzite).

- Empty space: empty slots, 3DS style. Widgets sit in the same slots, in several sizes.

## Widgets
- Built: Most played (wide, large), Play time and Clock (small, wide, large). Five colours. A on an empty slot adds one; A on a widget changes, moves or removes it.
- Three layers, so a theme can redraw everything: `home_widget.gd` is what the player chose, `widget_facts.gd` is what it says, `pocket_widget.gd` is how Pocket draws it. A theme brings its own drawing class and its own shade for each colour name.
- `play_log.gd` notes minutes per day and game from now on. Each Steam account has its own last total. A total of 0 after there was one is a file that could not be read, and is passed over. A game first seen with 0 only counts what was played after that, and no more than there was time for. Why it counts itself: Steam and Heroic keep totals only, and Epic's launcher nothing. It also notes the day it began (`since`), so that a day without playing is not taken for one nobody knows about. Days are counted by the calendar, as with summer time some have 23 or 25 hours. The newest 400 are kept by number and not by age, or a clock that jumps ahead would clear them all.
- **Play calendar** (`days`): `play_days.gd` counts (which day is where, how strong, which times fit a size), `day_plan.gd` finds the place of everything, `day_shades.gd` the colours, `day_chart.gd` draws. A theme can use the first one with a drawing of its own.
  - Squares are placed in whole pixels of the screen. `DayPlan` tries the words above and beside, one to three strips, and with or without the smaller words, and takes the largest squares, at least about 9 points. A new size or time needs only a line in `PlayDays`.
  - It is drawn once: `PocketGrid` scrolls by whole pixels, so only another colour, screen or place between two pixels draws it again. Hundreds of small rounded boxes would be one draw call each; pictures of one square go in one.
  - The four strengths have the same contrast from one to the next (at least 1.25), whatever the accent and the card. A pale accent gets a deeper last step for that.
  - The time chosen stays when a size cannot show it, and comes back with the size. Never chosen, each size shows what suits it.
  - `week_start.gd` goes by the country of the system's language, since Godot does not know. On a handheld that is often "en_US", so Sunday.
- **Extra wide** (`XL`) is four cells, and six in three rows. It can be wider than a narrow screen; that scrolls then.
- Ideas and the look in all three themes: design/concepts.pen, "Widgets / ...".

## Stack: Godot 4.8 (chosen 29 December 2026)
Same small home screen in each, measured on Jordane's PC at 2560x1600:

| | Idle CPU | Moving CPU | Memory |
|---|---|---|---|
| Godot 4.8 | 2.7% | 3.9% | 139 to 174 MB |
| Qt Quick 6.12 | 0% | 4.1% | 156 to 189 MB |
| Electron 45 | 0.1% | 8.4% | 394 to 414 MB |

- Why Godot: Linux and Windows builds from one machine, no container; SDL3 controllers that follow Steam Input; shaders and real 3D for the Room theme; MIT.
- Cost: a Godot thread wakes 1000 times a second (about 1% of one core), even behind a game. Qt Quick is the fallback if battery use is bad.
- Tauri was not measured: it uses WebKitGTK on Linux, which others report as slow.
- X11 on purpose: Steam tracks focus, and so the controller layout, for X11 windows only.
- Steam is read by our own code. Heronite's crates (GPL-3.0) are not used.

## How the newer parts work
- **One Uchii button** (Jordane, 2 January 2027: "keep it simple, and then strip what we don't need", plan A in `design/uchii-button`). The player picks the button that opens the quick settings, and that is held for shortcuts. What the others do follows from that and is shown, never asked.
  - `uchii_button.gd` has the choices and the whole table of what follows, and knows no page. A test holds for every choice that the game has one View and one Menu, and that just the chosen button opens the quick settings. `button_words.gd` has the words.
  - `controls/uchii_button` is for the handheld, `controls/uchii_button_pads` for controllers by maker and product, `controls/uchii_button_others` for the rest. Two of the same kind share a choice, and a controller that changes its mode is another one.
  - Six settings of older versions became this one (`UchiiButton.carried`). They are read once, when the file is, and stay in it for somebody who goes back. A mark in the file keeps them from coming back after a reset.
  - `button_picker.gd` draws the choices as tiles and saves, `button_finder.gd` listens. Both can be used on any page: they get the `ButtonMap` and a way to open a layer, and say `chose`. `ButtonsPage`, `PadButtonLayer` and the first setup use them.
  - In the setup (`buttons_part.gd`, `setup_picker.gd`) the picker belongs to the part and not to the page, which is drawn anew at any time: the layer that listens for a press answers the picker that opened it. Without a handheld a choice there counts for every controller (`for_all`), and only a pressed button stays with its own. With a keyboard only, the step teaches F1 and has no choices until a controller is connected.
- **Escape ends no game while a controller is connected** (`RetroArchSetup`, `EmulatorSetup._dolphin`). On a desktop Steam does not take an emulator's window for its game and uses its desktop layout, where B and Menu send Escape. RetroArch and Dolphin ended at that, Dolphin without a saved place. Seen on the Legion Go on 2 January 2027, and pressed in both real programs on the PC. A key the player chose for it stays. PCSX2 and PPSSPP only open their menu.
- **The handheld's buttons** (`button_map.gd`): it loads a changed copy of InputPlumber's current profile over D-Bus (no admin rights). A button for our menus sends F13 or F14 while Uchii shows; in a game the Uchii button sends a D-Bus signal. The name of our map ends with the choice it is for, so a new choice is a new map. A small watcher outside Uchii's process tree puts the original back if Uchii dies. Both read it from a note, so without room for that note our map is not loaded.
  - There are maps in which each button says what it is: "find" while the player looks for a button (F13, F14, and F17 to F23 for the back ones), and "learn" while a shortcut or a Wii button is set, by what each is in a game.
  - Back buttons are those InputPlumber names `LeftPaddle1` to `RightPaddle3`. M2 of a Legion Go comes as `RightStickTouch` and only counts there (`UchiiButton.HAS_SIDE`): elsewhere that is a thumb resting on the stick.
- The page (`buttons_page.gd`) is drawn by `handheld_picture.gd` from `handheld_shapes.gd`. `handheld.gd` has the names, how each handheld is known, and the makers' guides it all follows. A new handheld is one more entry in both; tests check that its lines meet the buttons and cross nothing. If nobody looked at a guide it gets the plain drawing, which shows no places. The drawings are ours; nothing of a maker's picture is used.
  - The page and the finder say `ButtonMap.look_for`, and `Layer.keeps` stops the buttons from opening anything. It is let go when they leave the tree, however that happens.
  - `ButtonMap.how` says whether InputPlumber took the last map. Until then the page says "Setting it". If it refuses, the hints go by the map that is loaded (`ExtraButtons.failed`), and it is tried again with the check every 10 seconds. If no buttons are found at the start, it looks five more times within about 80 seconds, and whenever the controls are opened.
  - Only the Legion Go was seen for real. A Legion Go S is sold with Legion L and R (Windows) or with a Steam Key and a Quick Access Key (SteamOS). Lenovo's PSREF lists both systems for the same model numbers, so on Linux its two are only "system buttons".
  - `left` is whatever InputPlumber makes Guide, `right` its QuickAccess, and so far that is also their side. On the MSI Claws MSI Button is left and Quick Settings Button right, on the Claw 8 EX the other way round (MSI's manuals). systemd's key list says left and right the wrong way round for the older ones; InputPlumber's issue 648 and the manuals agree with us.
  - On the Claw 8 EX the two do each other's work (Jordane, 2 January 2027: a button should do what its name says). That is `switched` in its entry in `handheld.gd`, and `UchiiButton` asks for it once InputPlumber named the handheld: the usual choice is "left" there, and with a back button, None or View and Menu held the two stay switched. So None needs a map of ours on that one. With View or Menu chosen it goes by place, as everywhere. Where our map is not loaded (games Uchii did not start, no Game Mode) they do what InputPlumber makes of them, and the page says that.
  - `controls/uchii_button` is "" until the player chooses, so a chosen "right" stays on a handheld whose usual one is "left". What an older version had in its file counts as chosen.
  - MSI, ZOTAC and Acer are known by the name of the mainboard (`Handheld.board`). InputPlumber's own name comes first. On Windows neither model nor mainboard is read yet: both are in the registry under `HKLM\HARDWARE\DESCRIPTION\System\BIOS` (`SystemProductName`, `BaseBoardProduct`).
  - `Handheld.back_name` has the names of the other extra buttons by InputPlumber's word for them. M2 of a Legion Go is `RightStickTouch` there; the `RightPaddle3` it lists never comes.
  - Left out on 2 January 2027. InputPlumber has no Guide for the GPD Win 4, Win Mini, AYANEO KUN and OneXPlayer X1. For the AYANEO 2 and 3 no front view by the maker with the names beside it was found, for the OneXFly no manual by the maker. The GPD Win 5 was not looked into further: GPD describes its two by what they do and gives them no name.
- **Pressing the button one wants** (`button_finder.gd`, what it says in `button_answer.gd`): on a connected controller nobody can keep a press from the game, so a short press is only for a button with a signal of its own. It is heard by `pad_watch.gd`, the reader that hears it in a game, because Steam hides buttons from the programs it starts. Godot's own events only help to tell what a button really is.
  - Many older controllers only number their buttons, and then `BTN_C` and `BTN_Z` are two of the four in front. They count as extra only on an 8BitDo, and `BTN_Z` where there is no `BTN_C`, which is Nintendo's Capture button.
  - Nobody is trapped: the button that goes back leaves when it is held, a tap beside the card and the keyboard leave, and it ends after 8 seconds of nothing.
  - A button of its own works in Uchii too. So while Uchii shows, `PadWatch` runs for those controllers, and for no other.
- **Settings** (`app/src/settings`, Jordane, 30 December 2026): `settings_page.gd` draws the page and moves about in it, and knows no setting. Each group is one file that gives its rows (`SettingRow`) anew after every change; `settings_desk.gd` has their order. A new setting is one more row, a new group one more file. What the groups need from `main.gd` is in `settings_tools.gd`. Deeper pages are still `UchiiMenu` and layers of their own.
  - Left and right change a row with choices, and only that. On other rows left goes to the groups. A direction that is held down does neither again, so it cannot race through the choices or run on into one.
  - `drag_list.gd` scrolls it: Godot's own ScrollContainer only follows a real finger, and in Game Mode a finger arrives as a mouse. Menus, Activity and other short pages have `touch_scroll.gd`, which is Godot's with that added. It does not roll on after a flick there. Rows in it need `Layer.on_tap`, or they keep the finger to themselves.
  - Places that lead to a setting use `main._open_settings(group, row, then)`, so that going back ends at its row.
  - `settings_reset.gd` says for every preference whether a reset takes it back or why it stays. A test fails for a new one without a place there. Which emulator starts a game and whose settings it uses stay: saves belong to them, and would seem lost.
- **Hidden stores** (`games/hidden`, `GameLibrary.shown`): the stores are read all the same, so play time goes on and turning one on needs no look. `HomeLayout` keeps the places of hidden games free from new ones, however many there are.
- **New versions** (`new_version.gd`): one question to GitHub's public API, off until chosen, never a download. What comes back has a size limit, its types are checked, its notes are only text, and its link has to be a release of this repository. A look by itself counts as tried before the answer comes, so nothing can make it ask again and again. It uses `RommRequest`, as a silent server would stop the picture with HTTPRequest. "No internet" is when nobody could be reached, "GitHub has trouble" everything after that.
- Starting again (`controls_reset.gd`) takes the choices out with `Prefs.remove` instead of writing the defaults, so that a later version can have better ones. A test fails if a new `controls/` setting is not covered.
- Names of those buttons: `extra_buttons.gd` says which one does what for the choice in use, and a test compares it with the map InputPlumber gets, for every choice. Only the handheld's own controls change. They can look like an Xbox, PlayStation or Valve controller, so Uchii asks InputPlumber which (`ButtonMap.pretends`). Another controller of that same kind cannot be told apart.
- The buttons of shortcuts are set by pressing them (`shortcut_layer.gd`), with the Uchii button held. In the map for that, `SpeedUp.held_by` can tell them apart; a test holds the two maps against each other. LT is left out because PPSSPP opens its menu with it. The button to go with it is RT at first (Jordane, 30 December 2026). Uchii's own cost behind such a game is the same, about 1% of one core on the PC.
  - To the emulators the Uchii button is always the key Pause, whichever button sends it, so a back button needs nothing new from them. On a connected controller it stays View: RetroArch, Dolphin, PPSSPP and PCSX2 watch for the held button themselves, and would need its number.
- Discord (Jordane, 30 December 2026): left out for now. Its friends, chat, voice and notifications are only for partners or its closed library, so little more than showing what you play would be possible. The emulators' own link to Discord is turned off.
- Opening with Game Mode (`game_mode_start.gd`): Steam has no setting for it, so Uchii writes a systemd user service that runs `uchii --headless -- --with-game-mode`. That waits until gamescope shows Steam (app 769), then asks for `steam://rungameid/`, as the library would, and asks again if nothing comes. Started any other way, Steam would not give Uchii the controller. The service hangs on `graphical-session.target`, which Game Mode reaches on Bazzite and which does no harm on the desktop.
- Pointer: `hand.gd` draws the glove as SVG (our own drawing), `pointer.gd` gives it to the system as its pointer, so it also moves smoothly while Uchii draws few frames. X11 wants colours multiplied by their opacity, and Godot 4.8 does not do that. It is for mouse and trackpad only (Jordane, 30 December 2026).
- **Finger or mouse** (`mouse.gd`): in Game Mode a finger arrives as a mouse. It jumps to its place, presses in the same moment, and moves only while it is down. A trackpad sends many small movements with nothing pressed. So the rule goes by the way before a press, never by the kind of device:
  - **It is a mouse** after three movements in a row with nothing pressed, 6 pixels or more together and never 300 ms apart, or when a wheel turns.
  - **It is a finger again** when, after a rest of 300 ms, one single movement of 24 pixels or more is followed by a press within 80 ms. Also when a press comes 24 pixels or more from where the pointer was, without any movement. Real touch events, the controller and the keyboard end the mouse at once.
  - After one such jump the ring waits those 80 ms, so a finger never moves it before its tap. Two movements before the press are always a mouse: a wrong guess there would cost a second click.
  - After a click the ring stays until the mouse is 5 pixels away. A hand trembles, and what opened has to start on its usual row.
  - Weak spots: a finger that comes down less than 24 pixels from the resting hand counts as a click, on what has the ring anyway. A finger within 300 ms of the trackpad counts as the mouse. A mouse that rests, makes one single movement and clicks within 80 ms counts as a finger, which can only happen when Uchii drew nothing meanwhile. A pen or a remote desktop that jumps to each click is a finger too, so there two clicks are needed.
- Quick settings over a game (Game Mode only): the button sends the D-Bus signal `ui_r3`, which the game never sees. `button_map.gd` hears it and starts a second Uchii (`panel_window.gd`) on display :0, through systemd-run so gamescope does not count it as a game window. While it is open the controller sends keys, so the game gets nothing. 
  - **One waits** (Jordane, 2 January 2027: "can take around a second"). A new Uchii needs 0.8 to 1.0 s on a Legion Go, nearly all of it Godot getting ready. So `ButtonMap` starts one with `--wait=<our process>` 4 seconds into a game and again after each panel. It draws everything once, sleeps, and reads one line, `open`, from its pipe. What belongs to this moment (game, theme, charge) it reads only then.
  - Its window is there all along, without `STEAM_OVERLAY`. In a hidden gamescope it is not among `GAMESCOPE_FOCUSABLE_APPS` and never has the focus. On a desktop and on Windows everybody would see it, so there, and for a controller without buttons of ours, a new one starts as before.
  - It ends when the game does, when its pipe closes, and when Uchii is gone: a game can hold the pipe open, so it looks for our process every 5 seconds.
  - Measured with RetroArch in a hidden gamescope on a PC, from the press: about 1000 ms before, 40 to 50 ms now, 500 ms when opened again right after closing. It uses 1.5% of one core.
  - `xprop` takes one `-set` in each call.
- **Holding buttons opens them too** (`panel_hold.gd`, Jordane, 1 January 2027), for controllers without a spare button: View and Menu at first, the Xbox button or one of its own if chosen. A short press stays Steam's or Game Bar's, so nothing is taken from anybody; the game hears View and Menu as well.
  - On Linux `pad_watch.gd` reads what the kernel says about each controller, because Steam gives the programs it starts a copy without the Xbox button. Files in /proc say they are empty, so they have to be read by lines. On Windows `helper/windows.c` asks XInput, where the Xbox button is only in a call that Microsoft does not document.
  - On a Legion Go nobody may read the real controls, so Steam's copy counts for the handheld unless another controller said the same a moment ago.
  - **Under Steam a program is not started as on a PC**, and both of these showed only on a real Legion Go (1 January 2027). Steam's overlay makes every program we start complain in its error pipe, and one whose pipe we already dropped is killed: keep all that `execute_with_pipe` gives. And systemd-run hands on nothing that says it is Game Mode, so the panel is told with `--over-game`.
  - A press counts in the panel once all of these buttons have been up for a moment: mostly they are before it shows, and no event tells.
  - **Open:** in RetroArch on Windows, View and Menu together also open its own menu, seen in the Windows machine with a made-up Xbox controller. Each alone does not. Its settings name only both sticks for that, and a fixed `input_menu_toggle_btn` changes nothing. On Linux it does not happen, in real RetroArch with the same settings.
  - On a desktop the panel is an ordinary window in front. In Sway it hides a full-screen game while it is open. Close game there only ends what Uchii, Steam, Heroic or Epic's launcher started.
- Close game (`game_closer.gd`) goes by the window gamescope has in front, not by store. That window gets WM_DELETE_WINDOW from `x_windows.gd`, because gamescope is no window manager that passes `xdotool windowquit` on. What that is gets noted when the panel opens, and only that ends: if it is gone when the player says yes, nothing does. A ROM game that Uchii started is ended by `RomPlayer` instead, but only when its window is in front, see the next point. After 6 s the rest gets TERM, then KILL. A Steam game is everything under its `reaper`; a Heroic one everything with the same `HEROIC_APP_NAME`; one from Epic's launcher everything with the same Windows folder (`WINEPREFIX`); else the family of processes. Steam, Heroic, Epic's launcher and Uchii are never in it. Tested in Game Mode with a stand-in and with Notepad in Proton, and on a PC with made-up Steam and Heroic families. Not tested: real Steam and Epic games.
- **Which game is in front** (`front_game.gd`): an emulated game can go on behind a Steam game, and Steam goes from one to the other without telling Uchii. So what Uchii started last says nothing. When the panel opens, the window in front is compared with the emulator and all it started.
  - The rows for the emulator, pausing, and saving or loading by button only work when that says yes. If nobody can tell, as with a window on a desktop that is not X11's, Close game names the emulated game, saves it if that can be, and nothing else reaches it.
  - After a look at Uchii it takes the emulated game for the one in front and looks a second later. While two games may run it looks every 5 seconds (`_front_told` in `main.gd`), so that the buttons, downloads and play time go by the right one. With one game it never does.
  - Time behind another game is no play time of the emulated one. In front of it, time in any other window counts for the store game, as it always did.
  - Without an emulated game behind it, a store game is still not followed after a look at Uchii: Uchii is only "away" then.
  - Tried with real windows in a hidden Sway and a hidden gamescope, and as a whole with stand-ins. Not tried: Windows, a handheld, real games.
- Of two overlay windows gamescope shows the more opaque one. Steam's becomes one while it shows its volume popup, so it is made a shade less opaque while our panel is open.
- Bazzite's OpenGamepadUI loads its own button map when a Steam button is pressed. Uchii hears that and puts its map back within half a second.
- Themes: `themes.gd` lists each theme, whether it has light, dark or both, and whether its accent can change. Each keeps its own settings (`theme_pocket/...`); the old `look/mode` moves over by itself. A custom accent is made darker or lighter if it would not stand out from the background. The first three presets are the brand colours of `design/brand.pen`; amber and lime are pale on the light background, so thin lines and the glow of the ring use a deeper shade there (`Themes.LINES`, `Look.c.line`). Blue and Green of 0.1.0 became Pool blue and Garden lime (`Themes.REPLACED`).
- Logo (Jordane, 29 December 2026): the smiling house. The dots of the two i's are its eyes, the U its smile. Name A, the white grid cover. The icon is B (Jordane, 30 December 2026): a white tile with the blue house, in the blue ring of a chosen tile on the home screen. All of it is flat, without shine or gradients. `app/icon.svg` is written by hand from the same shapes as `design/brand/*.js`, with a larger house so that it reads at 16 pixels.
- Art in Steam: drawn in `design/brand.pen`, page "Final art", and exported at 1x into `app/steam`; `docs/images/banner.webp` is the wide one at 2x, and in `steam-page.webp`, a real screenshot, the icon was replaced by hand; `packaging/icon.png` is `app/icon.svg` at 256 pixels. `steam_shelf.gd` puts it in place at every start. Steam shows it after a restart. A shortcut added by hand gets it too.
- Linux needs glibc 2.34 or newer (Ubuntu 22.04, Debian 12, Fedora 41 and Arch were run in containers; Ubuntu 20.04 fails).
- Home screen order: every tile stays where the player put it, unless a sort is on. `home_places.gd` keeps the cell of each game, per number of rows; a number of rows nobody arranged takes its order from the last one that was. The first start lays games out with the last played first and freezes that. A new game goes after the last one and never gets the place of one that is not here: the stores are read before the ROMs, and a card can come late. `HomePlaces` notes the day a game was first missed at two looks in a row (`gone`). From the next day on, only as many of such places as fit on one screen are kept free, or players who removed many games would get new ones ever further away. The places themselves stay noted. A removed one leaves a gap, a game under a new or resized widget waits in the nearest empty slot.
- Moving (`HomeLayout.step_aside`): what is held trades places with what is beside it, and each step is kept, so going back undoes it. If a widget is in the way, the widget goes to one side and everything along that side to the other. Only when nothing fits side by side does it hop over, to the first place that fits.
- Sorting (`game_sort.gd`, `home/sort`) stays on and leaves the player's own places alone. Moving a game while sorted makes the order that shows the player's own, with one step back. The install date is when the game's folder was made, as no store notes it.
- **What goes on** (`activity.gd`): every download tells `Activity`, which also decides what the status pill says and for how long. A task under half a second is not mentioned. What the player started has words while it runs and a sentence at the end; what Uchii starts has only a ring. News waits while the pill is not in sight, during a game, and while another window is in front. A problem leaves a dot until Activity was opened.
- **Who tells it** (`activity_feed.gd`): the words for covers, installs and RomM. `trouble.gd` has what comes from outside: a refused key, no internet, a full drive, each told once. No internet is one line in a session and leaves no dot, as that is normal on a handheld.
- **Needs you** (`needs.gd`) is worked out from how things are each time: folders without an answer, refused keys (`refused` in `accounts.cfg`), downloads that wait. So it goes when it is solved, not when it was seen.
- **Writing files** (`safe_file.gd`): under another name first, then the size is checked, then it gets its place. Pictures, covers, settings, keys and play times go through it, and `is_there` counts an empty file as missing. Godot does not say when the last bytes did not fit, so the size decides.
- **New games** (`game_looks.gd`): the keys and paths before and after each look are compared. The first look of a session counts nothing. New games are told also when nobody asked, since the player has mostly just installed them; a look by itself that finds nothing stays silent. A game that moved from Heroic to Epic's launcher keeps its key, and a ROM with another system keeps its path, so neither is new.
- **Coming back to Uchii** (`library_watch.gd`): it does not look for games again, it asks when things changed last: the stores' own lists, and at most 400 folders with ROMs, those highest up first. A file put in or taken out changes the time of its folder, so the files are not touched: that is what takes long on a slow card. At most every five seconds, on a worker, never during a game. Only the part that differs is read again, and the page is made again only if the result differs. Not noticed: a ROM that was replaced under the same name, or one added deep below the 400 folders. **Look for games again** finds those.
- **A card that comes late** (same file): on a Legion Go with Bazzite, Uchii looked for games 19 seconds before the card was mounted, and nothing made it look again (1 January 2027). So every two seconds it reads the list of what is mounted, which touches no drive, and compares the folders when a drive came or went. The stores are looked at again too, as Heroic and Epic's launcher keep their lists in the home folder and a game on a missing card is left out. What containers and the system mount is left out: Docker alone changed that list thousands of times in 45 seconds.
- **Did it start?** (`start_watch.gd`, `start_check.gd`): no store tells. After a minute without a window Uchii looks for signs: a process of the game or of what prepares it, Heroic still there, or an update that waits. With a sign it goes on waiting or says what it is; without one it says "did not start". Going back by hand ends the watch without a word. If the game comes within three minutes after all, the message is taken back.
- **The status pill** (`status_pill.gd`) belongs to `main.gd`, not to the banner, which is made again with every change of the library. It wakes the full frame rate when it moves: at rest Uchii draws 30 frames a second, which shows.
- **Reports** (`problems.gd` notices and cleans, `reports.gd` sends, `report_layer.gd` shows): to Sentry's free plan, project `uchii`, 5000 a month for all players. `UCHII_REPORTS` sets another address, or `off`; use it in every test.
  - Uchii posts them itself. Sentry's add-on for Godot was tried: it puts the path of the program, so the user's name, into a crash, and runs a second program alongside. It would add the state of every thread.
  - Downloads are made with Godot's debug template (`build.sh`). The release one says nothing about most mistakes in scripts, or crashes on them. Speed is the same, memory about 10 MB more.
  - Sentry looks up the city from the sender's address even when it does not keep the address. Each report brings `user.geo` along to stop that, and the project has a rule that removes it (Security & Privacy). Look at a real one in Sentry after changing this.
  - A crash is found in the log at the next start, by Godot's own words "Program crashed". Being ended by Steam leaves no such words. Not tried on Windows.
- **Button icons** (`button_icons.gd`, `controls/icons`): one table of names by place, for four kinds of controller. `Pad` tells it when another controller is used, and the hints are drawn again only if the kind changes.
  - Godot 4.8 and its SDL3 number face buttons by place, on Nintendo pads too: `JOY_BUTTON_A` is the bottom one, printed B. SDL also turns round what Steam sends with "Use Nintendo Button Layout", Steam's default. If the player turned that off in Steam, A and B, and X and Y, come out the wrong way round.
  - Behind Steam Input SDL reads the file in `SteamVirtualGamepadInfo` and gives the real controller's name and maker. Godot reads them once, when the controller connects.
  - InputPlumber can pretend to be another controller, a DualSense for example. Automatic then shows that one.
  - In the quick settings over a game the keys come from the handheld itself, so Automatic is Xbox there, or Steam Deck on one.
  - In colour (`controls/icons_colour`) they are all on `Look.c.button`, a dark button, whatever they are drawn on. A Switch and a Steam Deck have no colours: theirs are from the Super Famicom and the first Steam Controller.
  - Not tried with real PlayStation or Nintendo controllers, or on a Steam Deck.
- **The ring under the mouse** (`Layer.on_hover`, or the third argument of `Layer.on_tap`): give each row a function that puts the ring on it and does nothing when it is there already. It runs for real movements only, so a page that opens under a resting mouse starts on its usual row.
  - While it runs `Mouse.hovering` is set. Then a page must not scroll, or the list would run away from the mouse. `main.gd` plays no sound: a sweep would tick like a ratchet, and the hand is seen anyway. The click has its sound.
  - One click does what A does. Rows with a bar are different: there A does nothing either, and the bar is dragged. Where a finger looks first and uses with the second tap, ask `Mouse.in_use`.
  - The banner and the hints follow once the ring stays for 0.07 s (`_calm` in `main.gd`), pictures and trailers after that as always.
  - **In the settings** the groups open as the mouse passes, up, down or to the left. To the right it is on its way to the rows and crosses other groups, also when the row is much higher or lower (`Mouse.heads_right`). Then the open group stays, and another one opens only where the mouse rests for 0.2 s. A click goes into the rows, as A does. The arrow to the left of a value moves when the next value is longer, so further clicks in the same place still go back.
  - A list with `DragList` tells `hovered` with the place in it, and its wheel is done already.
  - What scrolls under a resting mouse asks `Pointer.look` to look again: after the wheel by itself, and by the tiles at the end of their own scrolling.
  - The second half of a double click is dropped when the first one opened or closed a page (`Mouse.is_second_click`), or it would start or stop something there.
  - What only has a button on the controller, such as a tab, gets a line instead of the ring (`Layer.light`).
- **Keys instead of buttons** (`key_hints.gd`): once a keyboard is used, every hint shows its key, taken from `Pad.KEYS`: the first one there for an action is the one shown. It goes before `controls/icons`, which is about controllers, and A and B traded does not trade Enter and Esc.
  - `Pad` decides. Only keys that do something in Uchii count, and typed letters. F13 to F16 are the handheld's own buttons (`ButtonMap`) and count as the controller. Over a game nothing counts, as the controller comes as keys there, nor for 1.5 s after. Nor does a key within 0.25 s of a press on the controller: Steam's desktop layout can send both.
  - Weak spot: a button that the player mapped to a key in Steam looks like a keyboard until the next press on the controller. Nothing in the event tells the two apart.
  - What names a button joins the group `HintButton.GROUP` and has `show_button`. `Pad.icons_changed` only calls that, so the page, the banner and its trailer stay. For what is about the controller itself use `Pad.button_word` or `ButtonIcons`, never `Pad.word`.
- Holding confirm opens the menu of a tile, holding X moves it: where that can be, the button counts when it is let go (`Pad.can_hold`).
- Continue playing (`resume`): Uchii notes itself what it started (`home/last_started`), because Steam writes that down late.
- Keys: `phone_link.gd` is a tiny web page, `accounts.gd` the file. RetroAchievements wants its key in the address, so `web.gd` never logs addresses.
- Achievements: Steam's local cache holds the totals and only about a dozen unlocked and locked ones per game. The full list would need a Steam Web API key.
- Trailers: Steam's HLS pieces joined into an mp4 (854x480, silent, 36 s), played by EIRTeam.FFmpeg. LGPL libraries as separate files. Godot 4.8 crashes on the first import after the add-on arrives; build.sh tries twice.
- Power mode is missing from quick settings when Steam started Uchii: SteamOS Manager refuses those programs.

## Epic's own launcher (`epic_library.gd`)

The new launcher for Windows and Linux is a preview, so its files can change. Looked at with 0.139, and compared with how Omakade, Hydra, Ludusavi and DLSS Swapper read them. No code was taken from those.

| | Its folder |
|---|---|
| Linux package | `~/.local/share/com.epicgames.eglv2`, pictures in `~/.cache/com.epicgames.eglv2/images` |
| Flathub, `com.epicgames.launcher` | `~/.var/app/com.epicgames.launcher/data/com.epicgames.eglv2`, pictures in `cache` beside `data` |
| Windows | `%LOCALAPPDATA%\com.epicgames.eglv2`, pictures in `images` |
| Windows, the older launcher | `%ProgramData%\Epic\EpicGamesLauncher\Data\Manifests\*.item`, names in `Catalog/catcache.bin` |

- `installations.jsonl` is a history with one JSON object in each line. The last line with an `installationId` counts. The first line has none: it is about the file. The last one can be cut short during a write.
- A removed game gets a line with only its `installationId` and `deleted: true`.
- `complete` is false during the first download and again during every update. An update still has `version` beside `pendingVersion`, a first download only the latter. So a game keeps its tile during an update, with "Update waiting", and a new one gets it when it is there.
- `artifactId` is the name Heroic knows a game by. So the key is the same, and its place, art and play time stay when a game moves between the two.
- Names and pictures: `cache/prod/catalog-cache.json`, `items.<itemId>.item`. A game missing there is called after its folder. The list in the folder of the account may know more names, but Uchii stays out of there, as out of settings and logs.
- Unreal Engine and add-ons are in the same lists and left out.
- **In both launchers:** Heroic starts it. That changes nothing for those who had it before, and Heroic knows the play time and ends with its game. If Heroic was removed but left its settings and the game, Uchii still tries Heroic.
- **Starting:** `com.epicgames.launcher://apps/<namespace>%3A<itemId>%3A<artifactId>?action=launch&silent=true`, given to `EpicGamesLauncher`, the Flatpak, or `xdg-open` for an AppImage. Without the first two ids the last one is enough.
- **Ending:** the launcher may stay open or pass the link on, so the end of its process says nothing. Uchii is back when it has the focus again, as with Steam. The launcher can show itself first, to sign in or update. If something takes the focus after that by itself, within three minutes of the start, it counts as the game (`_is_late_start`).
- After a minute without a window or a sign of the game Uchii shows the home screen again and says so, as with Steam. A long update goes on in the launcher.
- **Play time** is not in its files. Uchii counts from the moment it loses the focus until it has it back, in `epic_plays.json`. Time in the launcher's own window counts too, and games started elsewhere do not.
- **Sleep is not play time** (`play_clock.gd`), for these, the Xbox app's and emulated games. Godot's clock stands still during sleep on Linux and goes on on Windows. So there Uchii adds up the time between its looks, and one gap counts for 30 seconds at most. That is far longer than Uchii ever waits behind a game, so nothing played is lost.
- In Game Mode the launcher has to be a child of Uchii, or gamescope would not show the game. So if the launcher stays open after Uchii is closed, Steam may say that Uchii still runs.
- Tried with a stand-in for the launcher and made-up files, and the reading with one real installation. Not tried: the Flatpak, Game Mode.
- On Windows 11 a real game from Epic was started from both launchers while they were closed, and ended. The two do not run side by side: the older one stops when it finds the new one, and the new one removes the older one and takes over its games. The id stays, so the tile does too.

## Volume, brightness, power, battery and sleep on Windows (`windows_helper.gd`, `helper/windows.c`)

- Godot has no way to ask Windows, so a small program beside `uchii.exe` does. It is started for each thing and ends at once; `scripts/helper.sh` builds it with a pinned Zig.
- Tried on Windows 11 in a virtual machine: volume and power mode, from the panel and by itself. Not tried, as that machine has none of them: brightness, battery, sleep.
- `PowerWatch` asks `uchii-helper battery` every two seconds while Uchii is in front, and on Linux reads `/sys/class/power_supply`. Plugged in and charging are two things: a full battery reports `Full` or `Not charging`, so the charger's own `online` decides.
- The power mode uses two calls of `powrprof.dll` that Microsoft does not document. Without them the row is not there.
- Handhelds have modern standby, where turning the screen off is what starts sleep.

## The panel and the extra buttons on Windows (`windows_buttons.gd`, `helper/windows.c`)

- `uchii-helper listen` stays while Uchii runs and ends with it. It has our shortcut (`RegisterHotKey`) and hears the handhelds' buttons as raw input, so it takes them from nobody: Armoury Crate or Legion Space may open as well.
- The panel is a second Uchii, on top of all windows. The helper lets it come to the front, or Windows would refuse. It takes the focus; a game may pause, and one that reads the controller in the background still sees it.
- Close game asks the window that was in front when the panel opened, and ends its process after six seconds. Stores and Windows itself are only asked. Nobody can tell there whether that window is a game, so the question names it: the helper says its title, or its program if it has none, in a line before each press. The title is never logged. An emulated game ends by its own process and keeps its own question.
- Reports: ASUS 0x5A with 0xA6 left, 0x38 or 0x93 right. Legion Go and Go 2 number 4, byte 18. Legion Go S without a number, first byte. Facts from InputPlumber and Handheld Companion. The latter is not free for commercial use, so none of its code may come in here.
- Tried in the virtual machine with a simulated ROG Ally and a simulated Xbox controller, over an app from Microsoft's store and a game of Epic's, both in a window. Not tried: exclusive full screen, Steam's games under it, any real handheld, the Legion ones even simulated.
- The Xbox button opens Windows' Game Bar, so it is not ours to use.

## Handhelds nobody here has

- The Linux code was run against InputPlumber 0.86.1 in a virtual machine that says it is a ROG Ally, Ally X, Xbox Ally, Legion Go S or Steam Deck, with simulated USB devices. On all of them Uchii knew the handheld, its maps were taken, the buttons did the right thing, and the old map came back. On the Xbox Ally only the right button: its Xbox button comes from the controller, which was not simulated.
- InputPlumber leaves a Steam Deck alone unless something asks it not to (`auto_manage: false`). Then Uchii finds no extra buttons there. What SteamOS does was not looked at.
- InputPlumber asks polkit before it takes a map. Its own rule lets the groups `wheel` and `inputplumber` do it.
- This says nothing about Game Mode, or about timing on the real thing.

## The Xbox app (`xbox_library.gd`, `xbox_art.gd`)

- Its games are packages like all apps of Microsoft's store. Gaming Services lists just the games in `HKLM\SOFTWARE\Microsoft\GamingServices\PackageRepository\Package`, which needs no rights to read. The folder of each is in the player's own part of the registry.
- The name and what to start are in `AppxManifest.xml`, or the name in `MicrosoftGame.config`. A package without a program is an add-on.
- Starting: `shell:AppsFolder\<family>!<program>`. The family is the name without the version, so it is the id.
- What is installed has only icons. Microsoft's public store catalogue tells where the poster and the wide picture are, asked for once per game by its family.
- The play time is ours, in `epic_plays.json` beside Epic's.
- Tried with Microsoft Solitaire Collection only. Not tried: a game from Game Pass, which comes in another kind of package but should be on the same list.
- The Flatpak may only write to its own folder. A game in a folder only the sandbox can see would not be found.

## ROMs and emulators (`app/src/roms`)
- **Which system a file is for** (`rom_scan.gd`): a folder's name, a type only one system has, a look at a few bytes, or one question for each folder (`roms/answers`, see `rom_answers.gd`). `RomScan.answered` keeps which files an answer is about, so that it can be changed. `rom_systems.gd` is the table; it follows ES-DE.
- **BIOS files** (`bios.gd`): known by size and MD5 from `app/roms/bios.tsv`, made by `scripts/make_bios_list.py` from libretro's System.dat (CC BY-SA 4.0, so it stays a file of its own). An emulator gets a folder with links under the names it expects.
- **Settings of our own** are in `user://emulators/<id>`, written by `emulator_setup.gd` and `retroarch_setup.gd`. What the player changes in the emulator stays; only paths and the controller are set at every start. Files are written under another name first, so a full drive leaves the old settings, and an empty file from an older version counts as new. If the emulator had settings before Uchii first started it, theirs are used (`emulators/settings`), decided once so that saves do not move.
- **Saves** are in `user://saves/<system>`. Where an emulator cannot be given a path, its folder is a link to there.
- **Inside a Flatpak** `XDG_CONFIG_HOME` and the like are set again by Flatpak, after its own `--env`. So the command is `flatpak run --command=env <id> XDG_CONFIG_HOME=... <program>`. The ROM and BIOS folders are given read-only.
- PCSX2 makes a folder `PCSX2` inside the one `-datapath` names. Dolphin and Cemu keep a controller by name or id, so that is written at every start.
- **Ending** (`emulator_run.gd`): close the window, then TERM, then KILL, six seconds each. Closing comes first because Cemu exits at once on TERM and melonDS and Azahar have no handler for it, so a save could be lost. `x_windows.gd` talks to the X server itself: xprop cannot send the message, and in a Flatpak only the server knows whose a window is.
- **Installing** (`flatpak_install.gd`): `flatpak install --user -y`, not `--noninteractive`, which prints no progress. Without a terminal it asks nothing either.
- **Cores** come from libretro's buildbot at the first start of a game. Its CRC32 finds damage, not tampering. `RommRequest` fetches them, so going back never waits for a silent server. It follows no redirect, and libretro's server sent none on 1 January 2027.
- **Borders** (`borders.gd`, `border_drawing.gd`): a RetroArch overlay, made as one picture for the exact screen, with the game's place as a custom viewport.
  - `video_viewport_bias_x/y` have to be 0, or RetroArch 1.22 moves the viewport.
  - RetroArch writes everything from `--appendconfig` into its own settings when it ends. So without `game.cfg` it would use the save folders of the last game, and a game does not start when that file cannot be written. And the values before the first border are kept in `before_border.cfg` and set again at the first start without one.
  - The community's pictures come from one commit of libretro/overlay-borders. Its licence is MIT, but the pictures were added by its keeper, not their makers, and show brands. So they are fetched by the player and never shipped, nor shown in our own pictures.
  - Raise `Borders.VERSION` when a drawing changes: finished ones are kept.
- **In the quick settings over an emulator** (`in_game.gd`): `ButtonMap` writes what is possible to `panel.json` just before it starts the panel, and the panel answers with a word.
  - RetroArch reads commands from its standard input, a named pipe only the player can open. Its network commands stay off: they listen on every address.
  - RetroArch 1.22 cannot be told in which slot to save, only to go up or down, and its own menu changes the slot too. So `save_in` checks where the state went and moves it. Locking the other states is not enough: RetroArch waits for a locked file and then writes over it. Newer versions have `SAVE_STATE_SLOT`.
  - Starting at a state (`rom_resume.gd`) is on unless the player turns it off, or **Save and close** would seem to do nothing. It uses `--entryslot`. A state holds the save memory of its moment, and RetroArch writes that over the file. So `save_in` first sends `SAVE_FILES`, then the state, and notes a hash of the save files. Only while they are the same does the state count. The time of the file says nothing: RetroArch writes it again at every end.
  - The others get keys through the X server's XTEST. Shift has to be down well before F1: Dolphin otherwise sees F1 alone, which loads the old state, and then saves that over the new one.
  - Tried on the PC with RetroArch, Dolphin, melonDS, PPSSPP and PCSX2.
- **The Display page** (Jordane, 1 January 2027: "Looks good, maybe go with display instead of picture"). Drawings: `design/emulator-picture`.
  - `display_options.gd` has what each emulator can do, in our words and in its own. `display_choice.gd` is what the player chose, for a game and for its system; the game counts for more. `display_page.gd` is the page. The panel is a program of its own, so it says what it has in one line each time (`display {...}`), and Uchii does the rest.
  - **At a start** `display_files.gd` writes only what was chosen. All games share an emulator's settings, so what was there before is noted in `display.json` beside them, and comes back for the first game without that choice. What the player changed in the emulator since then stays. Dolphin gets it on its command line instead.
  - **While it runs** (`display_live.gd`): emulators only have keys that go one step on. A worker goes from what it knows to what is wanted last, however fast the player presses. PCSX2 writes each step in its log, so there we read it. When nobody can say any more what it has, the row stops claiming it.
  - The keys (`display_keys.gd`) are set up only after the page was opened once (`display/opened`), and never over one of the player's. So nobody who leaves the page alone gets other settings. On Linux a key goes straight to the emulator's window (`XWindows.hand`), as our panel has the keyboard. Dolphin looks at the keyboard itself and gets a pipe. On Windows keys only reach what is in front, so they wait until the panel is gone.
  - **RetroArch's effects** (`app/effects`, from libretro, GPL) come as `.glslp` for its older way of drawing and `.slangp` for all others. Both are offered, so nobody's video driver is changed.
  - **Start again now** is the usual save and close and then a start at that place, also when **Start at your last saved state** is off (`RomResume.once`). If the place was not saved, it does not start again. The state for it is in `closed/again`, beside `closed` and `closed/before`, so it pushes no other one aside (Jordane, 1 January 2027, after a game seemed frozen by it). It counts until the game is closed the next time: saved, that place takes over; without saving, the last place counts again and the file stays.
  - PPSSPP and Cemu have no way to change anything from outside while a game runs.
  - **Cemu 2.6** has no save states, no pause and no key for speed (its menu has the speed). Its keys are fixed in the program: F11 for full screen, and without that its menu bar shows, F12 for a picture, Ctrl and Tab for the other screen. The next version lets the player choose some and adds one for fast forward, so look again then. In Game Mode `GDK_DPI_SCALE` makes the menu as large on a sharp screen as at 800 lines (`EmulatorRun.menu_size`).
- **Paused under the quick settings** (Jordane, 1 January 2027: "an option so that when quick settings is opened, supported emulators can be paused"), `roms/pause`, off at first. `game_pause.gd` stops and goes on, `pause_signs.gd` says how the game stands, `pause_keys.gd` has the emulators' settings.
  - All of them only have a key that goes from one to the other. So nothing is pressed before it is known how the game stands. One the player stopped is not touched, and every step is checked. A worker goes to what is wanted last, however fast the panel opens and closes.
  - **How it is known:** RetroArch answers `GET_STATUS` on its standard output, which goes to `answers` in its folder while the setting is on. PCSX2 writes `Pausing...` and `Resuming...` in its log. melonDS has the pictures in a second in its title only while it goes. In Dolphin the thread `CPU thread` or `CPU-GPU thread` sleeps, in Azahar `VulkanWorker`, so with OpenGL in Azahar nobody can tell and the game goes on. For PPSSPP we look whether anything changes in the PSP's memory, a file only this user can open. Its debugger would say it, but opens a port.
  - **How it is stopped:** `PAUSE_TOGGLE` in RetroArch's pipe, a pipe in Dolphin (beside the player's key), and Space, F8, Insert and F4 handed to the windows of PCSX2, PPSSPP, melonDS and Azahar. F9 in melonDS opens a file. If the player has that key for something else, that emulator is left out.
  - It stops when the button is pressed, not when the panel is there, which can be a second later: the controller is the panel's from then on.
  - **Before anything the player picked**, `RomPlayer` waits on its worker until the game goes (`GamePause.wait`). That is for every row and for every end of a game.
  - **The Display page:** Dolphin and PCSX2 draw nothing new while they stand, so in all of them the game goes on as long as that page is open. The panel says when it is left (`display {"left":true}`).
  - **If Uchii dies:** what was stopped is in `paused.json` before the key is pressed. A watcher outside Steam's process tree, a systemd unit of the user, waits for the end of Uchii and then runs `uchii --headless -- --go-on`. The next start of Uchii looks too. If the watcher cannot be started, nothing is stopped.
  - The process is never stopped itself (SIGSTOP): then nothing could be saved or closed, and only we could wake it.
  - **Focus:** under gamescope the emulator keeps the focus of its own display while our panel is open, so the emulators' own settings for that do nothing there. On Windows keys only reach what is in front, so there it is those settings (`PauseKeys.FOCUS`), and the game also stops under any other window. Azahar's own never goes on again (read in its source, 2127.1.1). RetroArch always goes on when it gets the focus back, also after a pause by the player (`runloop_pause_toggle`), and Uchii cannot ask it there how it stands.
  - Tried on Windows in the virtual machine (1 January 2027) by the games' own counters, ten times in each of the four: 0 pictures while open, all going after, also after five quick ones. Stopped by the player first: stays so in PCSX2 and Dolphin, not in RetroArch, not tried in PPSSPP. Uchii killed there: not tried.
  - **Hardcore mode:** read in the sources: RetroArch, Dolphin and PCSX2 refuse to pause again too soon. Then the game goes on under the panel. PPSSPP has no such limit. Not tried with an account.
  - What was in the settings is noted in `pause.json` and comes back when it is turned off, by `FastSpeed.keep`.
  - Tried on the PC in a hidden gamescope with two displays, with the Flatpaks: ten times in a row in each, by the game's own count of pictures (RetroArch, PCSX2, Dolphin, PPSSPP), melonDS's own measure and Azahar's drawing thread; stopped by the player first; five quick ones; every row; the panel and Uchii killed. Not tried: a handheld, real games.
- **Restart game** (Jordane, 1 January 2027): RetroArch has a command for it. For all others `RomPlayer` ends the game as **Close without saving** does and starts it again, from the beginning whatever the setting for that says (`RomResume.anew`). That needs no key in the emulator, so it also works with the player's own settings and on Windows.
- **Closing a game, with its place or without** (Jordane, 30 December 2026): where the emulator can save the place there are two rows, **Save and close** and **Close without saving** (`closing_rows.gd`, `quick_panel.gd`). There is no setting for it: the emulator always writes, and Uchii keeps or throws away. Where nobody can choose (Close Uchii, leaving inside the emulator, ended by Steam) it is kept, as it has a place of its own. `roms/keep` of 0.4.0 is ignored.
  - The choice is noted in `closed.json` before the emulator hears of it, so it counts also if Uchii is gone when the game ends. It counts for 150 seconds: if Uchii was ended before it could ask, the game went on, and its end hours later is another matter.
  - After closing without saving, the place from the time before stays, and the next start goes there only by the same rule as ever: the game itself has saved nothing since. If it has, it starts as usual. RomM gets the new save without a state, as a state only goes along with the save it belongs to (`KeptStart.newest`).
  - Ten seconds of playing count when the player says **Save and close**, not otherwise.
  - Emulators that cannot have one row, and its question names what helps (`InGame.advice`). In hardcore mode no state can be loaded, so there it is one row too.
- **Saving when a game closes** (`kept_state.gd` keeps it, `kept_start.gd` goes back to it, `auto_state.gd` has RetroArch's settings, `pcsx2_state.gd` is about PCSX2, below). RetroArch does it itself, by `savestate_auto_save`, instead of being asked through the pipe.
  - Why: it writes the state after the last picture and the game's save right after it, so both are from the same moment. It does so however it ends: closed by Uchii, left inside, or ended by Steam. Asked through the pipe, it would have to answer, it could write into a slot of the player, and the game would run on for a moment.
  - `.state.auto` is written in place, twice, so a full drive or an end in the middle leaves half of one. So it never stays there: after the end it moves to `saves/<system>/closed/<game>.state`, and the one before that to `closed/before`. That happens only if `StateFile.is_whole`; a new name needs no room on the drive. If the new one cannot get its name, as a virus scanner on Windows holds it, the last one goes back to its place (`KeptState._replace`). If Uchii was gone by then, the next start of Uchii or of the game does it (`open` in `closed.json`).
  - A handheld that also runs Windows can start with a clock hours ahead. So how long a game ran is measured without the clock, and if Uchii was gone meanwhile, a state from before the start is kept.
  - RetroArch loads it through a link `<game>.stateN.entry`. That is what `--entryslot=N` looks for before slot N, and it never writes there. To load it by hand, the link is slot 999 for two seconds. `savestate_auto_load` stays off.
  - RetroArch keeps what it was started with, so these two settings stay in Uchii's copy of its settings; a player who uses their own is never touched. If RetroArch is set to load by itself, **Start at your last saved state** is turned on instead.
  - Less than ten seconds of playing does not replace what is there: it would be a title screen. Two saves in a row on one still push out the older ones, which is why the second copy is there.
  - It counts for a start only while the game's own save is the same, like a slot. Where a core keeps saves in folders below (3DS), only right after the time it was made. By hand it can always be loaded, by the same core.
  - While it is being written the emulator gets more than the usual six seconds, at most thirty more. One that hangs does not.
  - Whether a core can do it shows only at the end. So the first time the question is "It saves first, if it can". One that cannot is told once and remembered for each game (`cannot`). In RetroAchievements' hardcore mode no state can be loaded, so nothing is promised.
  - Not for the others. Dolphin and melonDS have only the player's eight slots, PPSSPP 2.0 has no saving at its end, Azahar and Cemu have nothing.
- **PCSX2 and the number of a controller** (`pcsx2_pads.gd`): it names controllers `SDL-0`, `SDL-1` and so on. For Steam's own ones that is the number at the end of "Microsoft X-Box 360 pad 1", and Steam can give another one after sleep, seen on a Legion Go on 1 January 2027. The game then hears nothing and looks frozen, in its own pause menu for example, whatever state is loaded. So each button is written for the numbers 0 to 3, unless there is a second pad. Before Uchii changes that file it brings it back to one line for each.
- **The same in PCSX2** (`pcsx2_state.gd`, `pcsx2_end.gd`, `ps2_card.gd`; read in the source of 2.8.2 and tried with it): `EmuCore/SaveStateOnShutdown` makes it write `<serial> (<crc>).resume.p2s` in the folder with the slots. Uchii moves that away, and starts with `-statefile`.
  - **Closing.** TERM always saves. Closing the window saves only in full screen, so TERM goes first. It may be asked only once: a second TERM ends it on the spot, and closing the window twice makes it crash, both without a state. Its game is a window inside a window, and asking both counts as twice, so `XWindows.outer` leaves out what is inside one that was asked.
  - On Windows there is no TERM, and `taskkill` closes the window, which Uchii always starts in full screen.
  - **A busy card.** For 300 pictures after a write to a memory card it will not close. It stops the game in the middle of that and shows a question, and the game stands still until somebody answers. So Uchii first waits until no card was written for 7 seconds, at most a minute. If the game runs slower than it should, the question can come after all: then Uchii presses Escape, which is "No" (on Windows `uchii-helper no` closes the question), waits again and closes the window, up to four times. It never ends PCSX2 by force while that question is there; the game goes on then, and the player is told.
  - **Whole or not.** It packs the state under another name (`.resume.p2s.`, six letters and `.part`) and renames it at the end, so a full drive or a kill leaves the old one. What is left under such a name goes at the next start.
  - **Whose state it is.** The name says the disc, not our game. So the time decides: it has to be from after the start of this game and before the start of the next one (`until`). Its log says which disc the game began with; a state made after the player changed the disc is kept but never started with, as PCSX2 loads it without a word and then reads the wrong disc.
  - **The memory cards.** A state does not hold them, and all games share the same two. Loading an old state writes nothing on a card, but going on from there and saving would go over newer progress. So a state counts only while nothing on the cards that could be this game's has changed since. `Ps2Card` gives a mark for each folder on each card, and a folder that changed is let pass only if it has the number of another game (`BESLES-12345...`), or is the console's own. A folder that this game was ever seen to write counts as its own, whatever its number. A card that cannot be read, another card in the slot, a folder without a number: it starts as usual.
  - The time of a card's file says nothing: PCSX2 writes a sum into it at every end. For the same reason the MD5 of the file is no use.
  - If another game has changed the card since, PCSX2 sees that by its sum and takes the cards out and puts them in again, for about a second, so that the game reads them anew. Tried: the game went on and saved well after that. A game that watches for this may say that the card was taken out.
  - **Slots.** One saved by our button is noted with the cards (`note_slot`), and is where the game starts if it is the newest. If a newer one was saved in PCSX2 itself, the game starts as usual, as in RetroArch.
  - **A slot from the future**, saved while the clock was ahead, looks newer than every later place. So each place is noted with the time of the newest slot then (`slot_at`), and counts as long as that is still the newest. Notes from before 0.8.2 go by the times alone.
  - **Damaged.** PCSX2 loads a damaged state without a word, and the game is broken then. So its MD5 is noted when it is taken in, and compared before a start. The one before it is only used when the last is damaged.
  - **After an update of PCSX2** its old states may not load. It then ends by itself within a second or two, without a question. Uchii sees that (`did_not_load`, which also takes a crash in the first ten seconds for one), forgets the state but leaves the file, starts the game from the beginning and says so. The states of one main version usually load in the next small ones.
  - By hand the state cannot be loaded while the game runs: PCSX2 has keys for its numbered slots only.
  - Nothing of it goes to RomM. A test holds that.
- **After a game** `RomPlayer.kept(game, choice, files)` tells that everything is written, before `ended` or `failed`, at every end of every emulator. This is where sending saves to a server can join.
  - `choice` is what ran it, such as `ra:gambatte` or `dolphin`. `files.state` and `files.picture` are full paths, or "" when no new state was made. `files.saves` are the paths of the game's own saves (`game_saves.gd`): by name in RetroArch, for others what changed while it ran, and nothing with the player's own settings. `files.how` is "kept", "cannot", "full", "broken", "hung", "refused" or "". `files.dropped` says that the player closed without saving.
  - With `files.late` it is about a time whose end Uchii did not see. It comes after the first look for ROMs, or when that game starts again.
  - The paths can change with the next start of the same game, so read them soon, or copy them.
- **Fast forward by button** (`speed_up.gd`): each emulator watches for the two buttons itself, with Xbox 360 numbers.
  - InputPlumber maps one button at a time, so the Uchii button sends its D-Bus signal and also holds down Pause (map "Uchii combo"). These are two mappings of the same button. In one mapping InputPlumber 0.86.1 takes them for a chord: Pause goes down 80 ms after the signal and up 160 ms after the button. Measured with the real one in the virtual machine: 80 ms before, 1 ms now. The emulators combine that key with a controller button. Uchii opens its panel only after a short press without another button of a shortcut.
  - For that it has to see the controller behind the game, which is off otherwise (`Input.ignore_joypad_on_unfocused_application`). `Pad.keys_only` keeps the menus still meanwhile.
  - PCSX2, PPSSPP and Dolphin do not add their own shortcuts to a file that has some, so all of them are written for a new one.
  - Tried on the PC, all but PCSX2, where saving and loading by button was tried on a Legion Go. The map with two targets was not tried on a Legion Go yet.
- **How fast** (`fast_speed.gd`): one choice for all emulators that have a speed of their own, in the settings only and not in the quick settings (Jordane, 30 December 2026). They read it when they start.
  - What was in the emulator's file before is noted beside it (`fast_speed.json`) and put back on "Fastest", unless the player changed it in the emulator meanwhile. The note goes only when the file really has the old values again: on a full drive, or while somebody holds the file, it waits for the next start. `display.json` does the same. RetroArch, melonDS and PPSSPP write the whole file again when they end, ours included.
  - PPSSPP's fast forward has no limit. With a speed, holding the buttons is its "Alt speed 1" instead. It had pictures a second (`FrameRate`) and now has percent (`AltSpeedPercent`), so both are written.
  - Dolphin's button takes the limit away, and its other keys change the normal speed in steps, which could leave a game at the wrong one. So it is left out.
  - Measured on the PC by the emulator's own clock, held and toggled, with the Flatpaks of RetroArch 1.22.2, PPSSPP 2.0.2 and melonDS 1.1: each speed within 1%, and the normal one before and after. PCSX2 is written, not measured, as that needs a BIOS.
  - RetroArch reads nothing from its standard input while the first button is held.
- **Saving and loading with two buttons** (`shortcuts.gd` has the choices, `state_buttons.gd` listens; Jordane, 30 December 2026): the button to hold is the Uchii button, as for fast forward. Uchii hears the buttons itself and goes through `RomPlayer.do`, as the emulators' own shortcuts have a slot of their own.
  - On at first only with the Uchii button of a handheld, which a game never sees. With View the game gets both presses. `controls/save_button` and `load_button` say "usual" until the player chose something, so that this can still be told.
  - An X server lets a hidden window draw about once a second, and Uchii waited for that: presses were lost. So it does not draw while it listens (`_listen_behind` in `main.gd`). It looks every 40 ms, and every 8 ms while the button is held. That costs 2% of one core on the PC, 1.3% without listening, and 4% while held.
  - If both buttons came since the last look, only saving counts: Y may have been meant for the game.
  - RetroArch takes the held button as its "hotkey". After five pictures it keeps all buttons from the game, and reads no commands either, until it is let go. So Uchii waits for that too (`RomPlayer.hears_later`). Raising `input_hotkey_block_delay` would make it save at once, but then games get RT while they fast forward.
  - From the press to the finished file, on the PC: RetroArch 90 to 190 ms with a usual hand, 80 ms after letting go; melonDS 170 to 210 ms, Dolphin 250 ms.
  - Which of the buttons the game sees: next point.
  - What gets lost by accident: RetroArch, Dolphin and melonDS remember in memory where the player was before a load. F12 undoes it in the last two (**Undo load**), RetroArch has no command for it, only its menu. Loading an empty slot in Dolphin overwrites that memory. The state that is replaced is copied to `saves/<system>/replaced` (`state_before.gd`), or kept by Dolphin and PCSX2 themselves.
  - The words on screen are the emulator's own and name the slot. melonDS says nothing about an empty one.
  - Keys go to the window in front, so Uchii asks the X server whose that is (`XWindows.front`).
  - Tried with PCSX2 on a Legion Go in Game Mode, with a real game (30 December 2026), and on the PC. Its slot 1 is the first; it shows no slot in the quick settings, as it keeps its own.
- **The second button stays out of the game** (Jordane, 1 January 2027: "Can we make it so the shortcut key, or when shortcuts are detected, the inputs don't go through to the emulator?"). Each emulator does it itself:
  - **RetroArch** keeps all buttons back while its hotkey is held, but only after `input_hotkey_block_delay` pictures, 5 by itself. With the Uchii button that is 0. With View it stays 5: that is the game's own, and with 0 a game would never get it again.
  - **Dolphin:** `@(A+B)` in a hotkey also keeps B from the emulated controllers while A is down; `(A & B)` does not. Uchii itself does the saving and loading, so X and Y stand in the hotkey for the speed as `(@(A+X) & 0)`: they are kept back and do nothing there. So no other hotkey is needed, and none of the player's is touched.
  - **PPSSPP 2.0.2** does it by itself for two buttons that are mapped together. Older versions may not.
  - **PCSX2 2.8.2 and melonDS 1.1** have nothing for it, see below.
  - Whatever is still down when the held button is let go is the game's from then on, in all of them.
  - RetroArch looks at the buttons once for each picture. If both come within the same picture (17 ms), the game gets the second one for that picture.
  - Measured on 1 January 2027 with test games that log every button they get, a made-up controller and the stand-in for InputPlumber. How many of 30 presses (10 each of RT, X and Y) the game saw, 0.7.0 first, then now:

    | Held | Emulator | Held 0.12 to 0.25 s before | Both within 0.025 s |
    |---|---|---|---|
    | Quick settings | RetroArch 1.22.2 | 0, 0 | 30, 10 (for one picture) |
    | Quick settings | Dolphin 2612 | 30, 0 | 30, 1 (for one picture) |
    | View | RetroArch | 0, 0 | 30, 30 |
    | View | Dolphin | 30, 0 | 30, 0 (up to 3 in other rounds) |

    PPSSPP 2.0.2, only fast forward: 0 of 10 each, before and now. When the held button was let go first, the game saw the second one nearly every time, in all of them, before and now. RetroArch's own keys on the keyboard do the same with 0 pictures as with 5. On Windows, in the virtual machine with a made-up Xbox controller: View and RT in Dolphin, 0 of 10.
  - **Dolphin was sometimes killed in these tests, and that is not from the new hotkeys.** It ended by itself in 2 of 4 rounds with View. Started without Uchii, in the same hidden gamescope, it was gone within seconds (exit 137, killed) in 6 of 110 starts with the settings of 0.7.0 and in 3 of 110 with the new ones. Started by Uchii, five long rounds each of loads with View: with the new ones it was killed once, one second after a start, and never in 293 loads; with 0.7.0 once, after 68 loads of one round, in 364 loads. The other five emulators had none. What kills it is not known, nor whether it can happen on a handheld. How the 2 rounds ended was not written down, so that they are the same is likely, not shown.
  - **Not for PCSX2 and melonDS, on purpose.** InputPlumber can send all input to D-Bus instead of the game (`InterceptMode`). Tried with the real 0.86.1 in the virtual machine, and left out, as input could stay cut off:
    - It stays cut off until some program ends it: also after the controller was away and came back, and after InputPlumber's steps for sleep and waking. If the button is let go meanwhile, nobody hears of it. That looks the same as a player who fast forwards for a minute, so a time limit would be either too long or too short.
    - The button that starts it by itself (`SetInterceptActivation`) can be set but not read. Bazzite's OpenGamepadUI sets it to Guide and B for its own menu, and we could not put that back.
    - Without that, Uchii would start it on the signal, 8 to 14 ms later there. But OpenGamepadUI listens to the same D-Bus events. By its source it takes the stick, A, B, LB and RB there as meant for its own menu, also while that is hidden. Not tried.
    - PCSX2 would no longer hear its own two buttons for fast forward. Uchii would have to hold down a key for it, and that would stay down if Uchii was killed.
  - **L and R in PPSSPP on Linux:** its controller code sends 193 and 192 for them, its own settings wait for 194 and 195 (2.0.2). So `PPSSPP_FIRST` has both, and a file with only the wrong ones is put right at a start.
- **Covers** (`rom_covers.gd`): libretro's list of names for a system is fetched once a month and compared without spelling, so other regions and older names are found.
- **Art for systems**: SteamGridDB has a page for each machine; `RomSystems.ART` holds their numbers, as a search by name finds games instead.
- **Search by hand** (`art_search.gd`): the page on SteamGridDB a player picks for a game is kept in `art/matches` and goes before everything else in `SteamGrid._where`.
- Whole covers (`cover_shape.gd`): all places on a page have one shape, the median of the covers there, or a table when there are few. A box of another shape stands in the middle of its place.
- Rolling on after a flick (`glide.gd`) goes by dragging, not by the kind of device: in Game Mode Steam hands a finger on as a mouse (`STEAM_TOUCH_CLICK_MODE` is 1).
- A whole system's covers are fetched when its page opens, three at a time, the ones on screen first. Three failures in a row end it: that is the connection. Nothing is fetched during a game.
- No Switch emulator is named, linked or looked for. The player can add one they installed.
- **On Windows** (`windows_emulators.gd`, `winget_install.gd`), looked up on Windows 11 25H2:
  - winget unpacks PPSSPP, Cemu and melonDS in `%LOCALAPPDATA%\Microsoft\WinGet\Packages\<id>_...`, needs no rights for that, and puts RetroArch in `C:\RetroArch-Win64`, PCSX2 and Azahar in `Program Files`. Its Dolphin is 5.0 and its download answers 403, so the player gets Dolphin from its own page.
  - RetroArch, PPSSPP, PCSX2 and Dolphin can be told to use our folder. Azahar, Cemu and melonDS look only beside the program or in the player's app data, so they start with the player's own settings.
  - Links to folders are junctions: real links need a right that players do not have.
  - Ending is `taskkill` without `/F`, which closes the window, and with `/F` after six seconds.
  - Tried in a virtual machine without a graphics card, started and quit from Uchii: RetroArch (GBA, the save landed in our folder), PPSSPP, melonDS, PCSX2 (a homebrew disc, with the BIOS for its region), Dolphin, Azahar and Cemu. Azahar did not close when asked and was ended after six seconds. Cemu shows its own first setup once. RetroArch's 3DS core did not start there, for want of real Vulkan. Not tried: a controller, real hardware, real games.
  - RetroArch keeps what it writes beside its program there, so `own_folders` sends all of it to ours.
  - **Writing a file is two steps there:** Godot takes the old one away before the new one gets its name. `SafeFile.move` tries again for half a second when a virus scanner holds the new one, and the new one is never deleted while it is the only one. Each file has its own lock, so one that is held does not stop the others. `SafeFile.read` reads each file that must not get lost: it gives it its name, or reads it under the other one, and opens it only once, as it can be held between two looks. If nobody can read it, `SafeFile.write` leaves it alone until it was read after all, or a single new setting would take the place of all others. A `.new` beside the real file never counts. Whoever deletes such a file on purpose deletes its `.new` first. For a save, the note that it is getting its place stays until it has it, unless the player went on meanwhile (`SavePlace.finish`).
  - RetroArch for Windows is built without `stdin_cmd_enable`, and its network commands would be open to the whole Wi-Fi. So `InGame` has `uchii-helper keys` press its keys, only while the game is in front. Game.cfg sets those keys at each start.
  - A key loads the slot RetroArch is at, and the player can change that in RetroArch. So while it loads, all slots with a state hold the one that is wanted (`InGame._load_in_place`). If it is at an empty slot it loads nothing. For a slot without a state they are all out of the way, so RetroArch itself says that there is none. What the player saves in RetroArch meanwhile stays: `loading.json` has the mark of what we put in the slots, and anything else in them is never replaced. Closing a game waits until the slots are back.
  - RetroArch's log of play time (`content_runtime_log`) remembers a slot and wins over `--entryslot` and `state_slot`, on Linux too. It is off in our settings.
  - Players may make no links to files, so the state a game starts at is a copy there, with a note in `closed` that it is ours (`KeptStart`).
  - Emulators write `\r\n`. `EmulatorFiles` did not know that in 0.4.0 and wrote sections twice; `_join` puts such files right.
  - Xbox controllers have other names and numbers than through SDL: PPSSPP calls them device 20 (`PPSSPP_XINPUT`), Dolphin `XInput/0/Gamepad`, and RetroArch swaps the numbers of View and Menu.
  - Dolphin needs `BorderlessFullscreen`, or its picture goes black under our panel and it minimises.
  - Tried in the virtual machine with a simulated Xbox controller: in RetroArch (GBA) saving, loading, fast forward from the panel and with View + RT, View + X and Y, saving at the end and going back there; in Dolphin saving, loading and moving in a menu; in PPSSPP its pause button; in PCSX2 with a counting disc of our own saving and loading from the panel, closing with and without the place, a busy card, and Uchii or PCSX2 ended in the middle. Not tried: fast forward in PPSSPP, Dolphin and PCSX2, a full drive with PCSX2, a real controller, a real RomM server.
  - Linux only: the date a game was installed.
- If Uchii is closed while a game runs that it cannot save, the game goes on. After a restart Uchii no longer knows it and cannot quit it. One that it can save is closed first (`main._leave`).

### Tried with the Flatpaks, on Jordane's PC (29 December 2026)

| | Free program it ran | Own settings and saves | Ended by its window |
|---|---|---|---|
| RetroArch | GBA, SNES, Mega Drive, N64, Dreamcast, PS1 | Yes, a save state came back | Yes |
| PPSSPP | PSP cube | Yes | Yes |
| melonDS | DS homebrew menu | Yes, no game that saves was tried | Yes |
| Dolphin | GameCube test suite | Yes | Yes |
| Azahar | 3DS homebrew | Yes | Yes |
| Cemu | Wii U homebrew | Yes | Yes |
| PCSX2 2.8.2 (31 December) | A counting disc of our own | Yes, states and memory cards | Yes, and by TERM |

### On the Legion Go, in Game Mode (29 December 2026)

Installed from Flathub, with free programs and button presses sent through InputPlumber.

| | Ran | Controls seen working | Close game |
|---|---|---|---|
| PCSX2, with a real BIOS | Pad tester, as a disc | Yes: buttons, D-pad, L1, L2 | Yes |
| RetroArch | GBA, N64 | Yes, with the stick | Yes |
| Dolphin | GameCube test suite | Yes: D-pad | Yes |
| Cemu | Wii U homebrew | Yes: D-pad and L | Yes |
| PPSSPP, melonDS | Programs that use no buttons | Not proven | Yes |
| Azahar | Crashes at the start | Seen on the PC only | - |
| RetroArch, Azahar core | 3DS homebrew, 4 starts of 4 | Yes: A and B | Yes |

- Azahar 2127.1.1 loads icons on the wrong thread (azahar-emu/azahar#2958). On the Legion Go that corrupted its memory in nearly every start; on the PC in none. Fixed after that release. One CPU core, fewer folders in its list or other SDL settings do not avoid it. So 3DS games start in RetroArch first: its core is made from Azahar's newest source and has no Qt.
- Behind Steam Input, Godot gives a controller the name Steam has for the real one. SDL calls it "Steam Virtual Gamepad" as a gamepad, and Dolphin goes by that (`EmulatorSetup.pad_name`). Its number is the same everywhere.
- PCSX2 gets one BIOS: that of the game's region, else the newest (`Bios.for_ps2`).
- An emulator outlives Uchii when only Uchii is ended. Steam then says "Game already running" until the emulator is closed too.

### The controller for Wii games (30 December 2026)

`wii_controls.gd` has the kinds, their buttons and the player's choices, `wii_setup.gd` writes them for Dolphin, `wii_page.gd` and `wii_press_layer.gd` show and change them.

- **Why:** Jordane played a game made for the Remote held sideways with Remote and Nunchuk. Its hints on screen stay those for sideways, so "2" was his A and "1" his RT. The buttons were right, the kind was not.
- **Whose buttons count.** Until 0.4.0 Uchii wrote them once. Now it writes them at every start, so:
  - `wii_controls.json` in Dolphin's folder notes what Uchii wrote last. A file that differs was changed by the player inside Dolphin. Files from before have no note and are compared with `FIRST_REMOTE` and `FIRST_PAD`, which stay as 0.4.0 wrote them.
  - Nothing chosen in Uchii: a changed file is left alone, except for the controller's name.
  - Something chosen: Uchii's counts. What the player had is first kept as a profile, `Before Uchii 1` and so on, which Dolphin can load too. The page offers it as **As set in Dolphin**, and games without a choice of their own go on with it.
  - Changed in Dolphin while a choice of Uchii's was in use: kept the same way, but games without a choice do not get it.
  - With the player's own settings for Dolphin nothing is written, and the page says so.
- **Xbox controllers on Windows** have other names there. The tables and the note have the usual ones, and `_named` puts in those of the controller of now at each start, also in what the player set up in Dolphin. `_common` goes back before anything is compared, so neither a file of 0.4.0 with the wrong names nor one that was put right is taken for the player's.
- **One controller at a time.** Dolphin starts with a GameCube pad in port 1 and a Remote, and both hear the same buttons. For a kind that was chosen, `-C` takes the other one out for that start only. A game that needs a Remote then says it has none. While nothing is chosen both stay, as before. A real adapter in port 1 is never touched.
- **Sideways:** Dolphin turns the D-pad itself (`Options/Sideways Wiimote`), so Up on the pad is Right on the Remote. Shaking is on RB, for the finger that has nothing to do while a thumb holds X and A. Tilting is on the triggers, which do it by degrees. RetroBat has 2 and 1 in the same places; Batocera has them on the right and the bottom button. Shaking is not on RT, as RT with the held button fast forwards.
- **Classic Controller by place, not by letter:** its a is on the right, as on a Switch, in RetroArch here, in Batocera and in RetroBat. EmuDeck does so for a and b only. The hints of a game then point to the right place. **Confirm in Uchii with** is not followed: it says that games stay as they are. Who wants the letters swaps two buttons.
- **Which games take which kind** is not known to Uchii. GameTDB has it by game id (`<control type="nunchuk" required="false"/>`), for nearly every Wii game. Its file says "anyone to use in any Wii-related project" and "Do not use without permission if you wish to use this file on a website". That is no licence, so nothing of it is used. It does not say which games are held sideways either.
- **Proved in Dolphin 2612 (Flatpak)** with a small Wii program of our own that says what it receives: all 24 presses with each kind, compared with the table by a script, with changed buttons, with rumble, with fast forward, and with several held at once. A state saved with one kind and loaded with another keeps the kind of this start. The same on Windows, started from its tile in Uchii, with Dolphin 2612 and a simulated Xbox controller in the virtual machine. Not tried: commercial games, the Legion Go, and a controller of another kind on Windows.
- A Wii program from the newest libogc sees no Nunchuk in Dolphin, one from devkitPPC's image of February 2024 does.

## Which messages appear, and achievements in emulators

Built on 31 December 2026, after Jordane asked for fewer messages where he wants fewer, and for achievements during a game.

- **Kinds** (`message_kinds.gd`): the part of an id before the first "/" decides. A test reads every call to Activity in the code and fails for an id without a kind.
- Only the words on the pill can be turned off. The row in Activity and the orange dot of a problem stay.
- Always said: ids in `ALWAYS`, a place in a game that could not be saved, and everything with `Past.is_yours`, such as a download that ends because the drive is full. Set that for a new trouble that only the player can solve.
- The same trouble from two parts of Uchii is said once while it waits or shows (`Activity._tell`).
- **Uchii draws nothing over a running game.** The emulators have pop-ups of their own, and `achievement_popups.gd` sets them, only where they run with Uchii's settings. Nothing is written before the player chose. What was there before is noted in `achievements.json` and put back on "As it is", by `FastSpeed.keep`, unless the player changed it in the emulator meanwhile.
- Looked up in the source of the released versions:
  - RetroArch 1.22.2, `configuration.c:2126` to `2142`: the `cheevos_visibility_*` keys, `cheevos_challenge_indicators` and `cheevos_unlock_sound_enable` (off by itself). `cheevos_token` is in line 1598.
  - PCSX2 2.8.2, `pcsx2/Pcsx2Config.cpp:1880` to `1915`, section `Achievements`. The token is in `secrets.ini` (`pcsx2/Achievements.cpp:440` and `1879`).
  - PPSSPP 2.0.2, `Core/Config.cpp:556` to `582`, section `Achievements`. It has places on the screen instead of switches, and -1 hides one. The token is in `ppsspp_retroachievements.dat` beside the settings.
  - Dolphin 2612, `Source/Core/Core/Config/AchievementSettings.cpp`, in `RetroAchievements.ini`. There is no setting for the pop-up of an unlocked achievement, so the page says that it always shows.
  - melonDS 1.1, Cemu 2.6 and Azahar 2127.1.1 have no RetroAchievements: no file about it in their source.
- **Signed in or not** (`achievement_login.gd`): Uchii looks only whether a name and a token are there. The web API key it has can only read, and signs nobody in to an emulator.
- **Hardcore mode** is on by itself in RetroArch, PPSSPP and Dolphin once achievements are on, and off in PCSX2. Then no state loads, so "Save and close" cannot take the player back. Uchii says so and never changes it.
- **After a game** (`retro_session.gd`): asks once, four seconds after the end, what was unlocked in the last so many minutes. The service counts them by its own clock, so a wrong clock here does not matter. What was told is kept in `retro_told.json`. `retro_games.gd` asks for something else (the lists of games and the progress in all of them), and a refused key is told once for both.
- **Tried** on Linux with the Flatpaks of those versions, a stand-in for RetroAchievements and an invented account: in RetroArch the pop-ups show, and are gone when hidden. In PCSX2, PPSSPP and Dolphin the values are in the files they read and still there after they ran. The steps to sign in were followed to the end in RetroArch, PCSX2 and PPSSPP, and in Dolphin until its window for it.
- **Windows**: the tests pass there, and the line that opens Dolphin was put into the Run box (Windows + R), with a space in the path: Dolphin opens with that folder. PowerShell would not take a line that begins with a quoted path, so the page names the Run box.
- Not tried: pop-ups in a running game on Windows, and signing in there (PPSSPP asks for name and password in a small window of its own), a real account, and the steps with a real controller.

## The long lists of games (`app/src/lists`)

Built on 31 December 2026: ROMs on the device, games on the RomM server and store games, three times the same page.

- `games_page.gd` moves and draws, and knows nothing about where games are from. A `GameShelf` gives it groups, games, filters and what a row says (`ListRow`). `rom_shelf.gd`, `server_shelf.gd` and `store_shelf.gd` are the three, and `saved_shelf.gd` is a fourth for saves, see below.
- `long_list.gd` has nodes only for the rows in sight, and asks for a row's words when it comes into sight. So nothing slow may happen in `row()`. File sizes come from a worker (`rom_facts.gd`), and so does the order of the server's games. `GameSearch.learn` takes titles apart on a worker, as that was what made a search slow.
- **There are no tick boxes.** What is done for many games is about exactly the games in the list now, and the menu's title says how many. Nothing there removes games.
- **Covers for many** (`cover_run.gd`): libretro, then the store, then SteamGridDB for what is still missing. "Again" only means pictures Uchii fetched: libretro's own file, `auto.*` from SteamGridDB, and store art in `user://art`. The old file stays until the next is written. After a day the names on libretro's server are asked for again, not after a month, when the player asks.
- **Many downloads** (`download_batch.gd`) are one line in Activity and one message at the end. The line is an `Activity.Task` with `many`, the same as for games that are sent (`send_feed.gd`): count and ring are about all of them, by bytes, and the panel opens it to show the game now, the next one and the stop. Those that did not work leave the total, so the ring still fills. While they arrive, Uchii looks for games at most every 5 seconds. More than 3 that still wait at the start are a batch as well.
- **Achievements of ROMs** (`retro_games.gd`) are found by name, not by the hash of the file, and the page says so. The version may be another one than RetroAchievements knows. The list of a system is asked for when it is opened, and kept for a month.
- Measured on Jordane's PC, with 3000 ROMs and 5760 server games: 27 ms and 119 ms until the list shows, and at most 43 ms for one frame while scrolling. Not measured on a handheld.

### The list of saves (`saved_shelf.gd`)

Built on 31 December 2026: **Your saves**, one row for each game with something saved here, on the server, or both.

- **Looking changes nothing.** `saves_here.gd` only reads files, on a worker. `saves_ask.gd` only sends `GET /api/channels`. `save_standing.gd` compares both with the same `SaveJudge` and the same rules as `SaveTrip.settle`, and writes no note. A test compares every file before and after, and another that a sync then does what the list said. Both ask `SaveTrip.judge`; what `settle` does around it, `SaveStanding.live` has to follow.
- What can be done from it goes through `SavesMenus` with its questions: choosing between two saves, going back to an earlier one, **Keep on RomM**, and **Look at all saves now**. There is no way to delete a save.
- **What is remembered never looks like it was just checked.** Answers of the server live as long as the page is open. Without one, a row says "On both last time", "Changed here since" or "Not checked yet", from `SaveNotes`. "Waits to be sent" and "Two saves to choose from" are known without the server.
- **An odd answer is never "no save".** Fifty games go into one question. One bad game spoils the whole answer, so that is asked again in halves until the bad one is alone. After 14 odd answers in a row it is the server, and the page says so.
- A round of `RommSaves` can end while an answer is on its way. When the notes of any game change, what is on its way is dropped and those games are asked about again.
- Only one question goes out for each picture, and the list is drawn anew at most every 0.15 seconds. A fast server otherwise kept the main thread busy for 2 seconds, as each answer came in before the last one was worked through.
- **Whose save it is.** RetroArch names saves after the game, but for the systems that `SaveUnit.ENDS` leaves out. melonDS does so too. PCSX2's saves are found on the memory card by the number of the disc, and its slots are named after that, which is known once Uchii has kept a place for the game. The others keep all games together: such a system has a group without a number, and says so there.
- When both are the same and the save came from another device, the row shows the time of that device, as the file here only has the time it was fetched.
- Measured on Jordane's PC, with 3000 ROMs, 500 of them with a save and 300 of those with a state of 2 MB, and 5760 server games: about 0.2 seconds until the list shows, under 2 seconds until all is compared, and at most 77 ms for one frame. Not measured on a handheld.
- Tried with a real RomM 5.5.2 on 31 December 2026: only there, newer there, the same on both and two to choose from were all told rightly, and looking changed nothing here or there.

## Games from a RomM server (`app/src/romm`)

The plan, its rules and what real servers do: [docs/romm-plan.md](docs/romm-plan.md). Built on 30 December 2026.

- **Connecting** (`romm_pair.gd`): the player enters the address on the phone page, and approves Uchii on their own server. `romm_address.gd` decides which addresses may use http. `romm_words.gd` has every sentence about it, `romm_phone.gd` the phone's side.
- The name Uchii gives itself there is made up once (`Accounts.device()`) and outlives "Remove", so that a server knows it again.
- If the server runs on the same device and the player enters `localhost`, the button on the phone leads to the phone itself. The device's own address works.
- **The list** (`romm_list.gd`) is `user://romm/games.json`. `romm_library.gd` asks for what changed at the start and after a game, at most every half hour, and on "Check again", and for everything once a week or after an update of Uchii.
- What is left out is counted (`left_out()`): systems not in Uchii, and names that must not become files. One dangerous name in a folder leaves out the whole game; a hidden file such as `.DS_Store` is only passed over.
- Tried with the stand-in, 6000 games in it, and with real servers, 5.0.0 and 5.5.2 with 714. HTTPS was tried with public pages only: bad certificates are refused. Not tried: RomM behind HTTPS or a proxy, a phone, a handheld.

- **Among the others:** `RomLibrary.shown(system)` is what is here and what is only there, by title. `of()`, `roms` and `systems()` are only what is here, so nothing counts, pins or starts a game that is not. `RommLibrary` shows nothing until the games here were compared with its list (`settled`), or a game that is here would show twice for a moment.
- **Covers** (`romm_covers.gd`) come when their game is on screen, three at a time, without the key, and not while a game runs. After three failures in a row it stops until the server answered again. After a download the game takes over its cover if it has none.
- **A download** (`romm_download.gd`, one file: `romm_file.gd`): the parts are in `<system folder>/.uchii/<name>/`, on the same drive, so the last step is only a new name. `romm_file.gd` writes on its thread, 256 KB at a time: a file of 4 GB took 2 MB more memory. The note beside a part has the size, MD5 and `ETag` it belongs to. A part without a fitting note starts again.
- It ends in three ways. **Wait:** no answer, key refused, a login page in between. The queue stays, and goes on after the next look at the server that works, or **Try again**. **Fail:** no room, a file in the way, not what RomM knows. **Stop:** the parts stay until Uchii ends, in case the player wants it after all.
- If a file is not what the list says, the list is read again once before that counts as a failure. A 404 alone drops no parts, as a proxy says so too while RomM starts. They go when the list no longer has the game, or has it and the file is still not found.
- If the folder the player chose is out, the whole queue waits (`folder`), and it looks every 3 seconds whether it is back. It never takes another drive. Who never chose one gets the first folder there is, as always: then the download on the card that went fails, its parts stay for a week, and the next one goes elsewhere.
- If the keys cannot be read at the start (`Accounts.is_unread`), nobody knows whether there is a server. The queue, the parts and the list stay, and go on at the next start.
- If Uchii is closed while the files of a folder get their place, `placing` in the queue tells the next start that those files are ours, not in the way.
- **What is ours** (`romm_record.gd`, `user://romm/downloads.json`): each file with its size, time and MD5, in the folder with every link followed. If the record is lost or broken, nothing can be removed. It outlives **Remove** in Accounts.
- **Removing** (`romm_remove.gd`) looks at all files before it deletes the first. Size and time must fit; if only the time differs, the MD5 decides, as cards can lose times. A link anywhere on the way is a no. Folders go only when empty, so saves in them stay.
- **Discs** (`romm_discs.gd`): Uchii writes the `.m3u` for systems whose emulator reads one, and it is in the record too.
- **Why a store of its own, "romm":** everything that starts, pins, covers or counts ROMs asks for `store == "rom"`, so a game that is not here cannot get in there by accident. After the download the game is found like any other and is a "rom".
- That list of discs does not disturb the comparison: the folder's name counts too.
- The number of a game changes when it is deleted and added again in RomM, so downloads are remembered by system and file name.

### Sending games to it

What is asked and why: [docs/romm-plan.md](docs/romm-plan.md#sending-games). Built on 31 December 2026.

- `romm_send.gd` has the queue: one game at a time, first its files, then the wait until RomM's list has them all (`_judge`). `send_job.gd` is one game and how far it is. After each piece only that one is kept (`sending_now.json`), as a queue can have thousands. `send_pack.gd` says which files make up a game. `romm_send_api.gd` asks, and `romm_piece.gd` reads each piece on its thread, so a large game needs no more memory than 8 MB.
- When all files of a batch are there, RomM is asked to scan once for all of their systems. A game of several files goes back to the queue for the rest after that.
- The time a game has to show up in RomM's list only counts once RomM took the request to scan, and starts again while a scan is still on: a large library takes longer than 12 minutes. When it was told that a file is complete and gave no clear yes, it is asked again; "gone" then means the file has its place.
- A long queue is gone through a few milliseconds per frame (`_looked`), and `RommLibrary.find` has an index. Meanwhile Activity hears nothing, and makes its line once at the end: with 3000 games one line for each took seconds.
- `send_menus.gd` has the question before, the settings and what the player has to do; `send_feed.gd` has one line in Activity and one message at the end. The question before has looked at all files, and hands them on: a disc game's `.cue` alone would make the total far too small.
- What the account may do is in `accounts.cfg` as `send`: "yes", "no" when the server did not give it, or nothing when it was not asked for.
- `RommSaves.why_not_there` is the question "could its save be kept there?" for a game that is not there yet. `came_there` sends the save after the game.
- `scripts/demo_sending.py` is the stand-in's part, compared with RomM 5.5.2.
- Left out: games that are a folder (PlayStation 3, Wii U, `EBOOT.PBP`), as RomM only takes a file at a time and names the game after the first one.

### Saves on it

The table of what happens when, and why: [docs/romm-plan.md](docs/romm-plan.md#saves).

- `romm_saves.gd` is what the rest of Uchii talks to: when to look and send, one round at a time. `save_trip.gd` does it for one game, and `save_judge.gd` decides, without a clock. `save_index.gd` finds the game on the server. While a save waits because the server was away, it asks once a minute whether it is back, and shows nothing until it is. The player is told when a save went, as one message for a round, and after each game whose save has to wait; what Uchii only tries by itself in between stays silent.
- `save_unit.gd` reads what a game has here, and says which systems are in. `save_place.gd` puts another save in its place and can be ended at any moment. `save_shelf.gd` has the earlier ones, in `user://earlier`. `save_notes.gd` is what we remember, in `user://romm/saves.json`: losing it leads to a question, never to a loss.
  - **When only the state there is new to us** (**Save states too** was turned on later), ours goes beside it and the player is asked. With the number of the snapshot we had last, the server would put ours in its place.
  - A note that something is getting its place also says which save that is. If the note could not be taken back on a full drive, the next start sees that the player has gone on since.
- **PlayStation 2** (`ps2_saves.gd`): the rules and the odd cases are in [docs/romm-plan.md](docs/romm-plan.md#playstation-2). `ps2_image.gd` is a card in memory, `ps2_pack.gd` one game's folders in one piece, `ps2_disc.gd` the numbers of the discs, noted in `user://ps2_discs.json`. `ps2_card.gd` stays what it was: it only looks, also at cards `Ps2Image` refuses.
  - `Ps2Image.read` says no to anything it does not know. Two things looked wrong and are not: the first BIOS versions write an end of the card (8176) that leads past it, and pages that were only erased have no bytes for finding errors.
  - Uchii changes PCSX2's sum at 0x210 when it changes a card. PCSX2 keeps that sum in its states, and takes the card out and in again when it differs, so a game never goes on with what it knew of the old card.
  - The server's `identity_hash` is no help: RomM 5.5.2 fills it for Game Boy only, and puts the file's MD5 there for the rest.
  - **Its state** (`pcsx2_state.gd`, `pcsx2_zip.gd`): `Here.state` is what the server calls it, `state_md5` the MD5 of the file. They differ only for PCSX2: RomM hashes what is in a zip, and refuses (400) a state sent with the MD5 of the file.
  - Tried on the PC on 1 January 2027 with two homes as two devices, PCSX2 2.8.2 and RomM 5.5.2, and a disc of our own that counts and lists the card: there and back, both changed with each answer, the server away and back, Uchii ended before the last step, PCSX2 running, a full card. The console read each card Uchii wrote, and the other game's folder had the same MD5 each time. With states, the counter and the start time in the console's memory showed that the game went on, and began anew when the save had moved on without its state.
- `save_state.gd` alone knows which state goes along and where one from the server is put.
- `romm_saves_api.gd` asks, `save_channel.gd` and `save_snap.gd` read the answers. `saves_menus.gd` and `saves_feed.gd` have the words.
- RomM hands the states of a snapshot on to the next one, also under a newer save. So a state says in its file name which save it belongs to, and is only taken with that one.
- An explicit `expected_current_id: null` makes a branch. Left out, RomM guesses, and could put ours on top.
- `HTTPClient.request` sends its lines only with the next `poll`, so `RommRequest` polls once before it pours out a large body.
- `scripts/demo_saves.py` is the stand-in's part for it, compared with RomM 5.5.2.

## Releases (29 December 2026)
- Licence: GPL-3.0. Repository: github.com/spicybackend/uchii. Its history starts at 0.1.0.
- A hand-written `CHANGELOG.md`, `scripts/release.sh` and a workflow that publishes a pushed `v*` tag. How: AGENTS.md. Changesets needs a `package.json`; release-please and git-cliff write notes from commit messages in a fixed form. For one app this is less to keep up.
- Screenshots use invented games (`scripts/demo_library.py`, art in `design/demo`, made with pen.dev's image generator).

## State: prototype 0.1.0
- Accounts, covers and RetroAchievements were tested against stand-in servers; the real ones only with a made-up key, which both refuse as expected.
- On the Legion Go (29 December 2026): own menus on Legion L and Legion R (sent through InputPlumber, not pressed by hand), Steam's map back after a crash, trailers, the phone page through its firewall. 6% of one core at rest, 22% with a trailer, about 245 MB.
- Epic games through Heroic or Epic's launcher: tested with made-up folders and stand-ins for both, not with real ones.
- Quick settings over a game were tested on the Legion Go with a stand-in game and button presses sent by software: no press reached the game, Steam's menu opens from it, and buttons are restored when the game or Uchii ends or is killed.
- Not tested: real keys, Legion L and Legion R pressed by hand, a real game under the panel.
- ROMs, not tried: real games, an emulator as AppImage, controllers other than an Xbox 360 one and Steam Input.
- First setup (`app/src/setup`), see [docs/setup-plan.md](docs/setup-plan.md) for why it is as it is:
  - `SetupStart` says who is new: the data folder has nothing in it but what is there before the first start, the same on Linux and Windows (`BY_ITSELF`): `logs`, `shader_cache` and `vulkan` from Godot, and `steam_art.txt`, which `install.sh` has Uchii write. Anything else, even an empty folder, belongs to somebody. A new file that Uchii or Godot writes before the question has to go in there, or no one is new any more. It is asked before anything writes a setting. `setup/step` holds the step, so closing Uchii loses nothing. At the end it is empty but stays in the file.
  - `SetupFlow` opens the pages for `main.gd`, which fills in a `SetupDesk` with what they need. `SetupWalk` goes step by step, `SetupAgain` is the one page, `SetupFresh` asks before starting fresh. All three stand on `SetupLayer`, which moves the ring between cards (`SetupPlace`).
  - Each part (`GamesPart`, `LookPart` and so on) draws itself large as a step and small in the page. All words are in `SetupWords`.
  - Pages are drawn again only when `_look()` differs, and the ring stays by name. So the numbers can grow while the player is there. A step is left out only when the player gets to it, never while they are on it.
  - Places on the home screen are not kept before the setup is over (`_note_new_games`), or a store that is turned off there leaves gaps. The first ones also wait for every look that still goes on, until what it found is on the screen. There is no limit for a drive that hangs. That needs no note of its own: without places the next start makes them in the same way.
  - On Hello the two face buttons are told apart by what they do at that moment, as Godot only tells places. For 300 ms after it nothing is heard, or the same press goes on to the next page.
  - The preview on the Look step is the real home screen in a `SubViewport`.
  - `AccountsDesk` is the work behind the accounts, for `AccountsLayer` and the setup. The page for the phone runs only while the step shows and nothing covers it, so there is never a second one. `account_changed` is only for a key that came or went, as it starts the RomM list over and stops a save on its way. A check of one that was there is `checked` (`_key_checked` in `main.gd`).
  - **Start fresh** first writes `reset.json`: an id, the parts and the step to begin at. That is the moment of no return. If it cannot be written nothing is done, and the page says so. Then settings and accounts change in memory and are written, each with the id in `[uchii]`. Any later write of a file brings the id along, so nobody has to note which are done, and a file with the id is never reset again. `boot.gd` finishes what is left before anything reads a setting, and only in the Uchii with the home screen. While the note is there but cannot be read, no setting and no key is written, as that reset would take it away again.
  - What waits for a RomM server (`SaveNotes`, `SendJob`) belongs to its address. Without a server it stays and nothing goes; only another address starts it over, and not while a save gets its place. Known, and left so: connecting another server and then the first one again has lost what waited for the first (as in 0.8.1). The saves and games here are not touched by that.
  - Known, and left: connecting the same address again in the very moment a save goes up can store it twice on the server, if that save differs on two devices. And if a look for games here ends in the middle of that, the save waits for the next start or the end of a game. Neither loses a save.
  - `SaveTrip.begin` binds a round to the server there is. `hear` asks nothing once it is over, and whoever waits asks `is_over` before it counts. A game that ends after the player connected another server keeps its save there: that is what the setting means, and saves that differ are asked about.
  - What was installed seems missing until the look after it is through, so `FlatpakInstall.here` has what the last look found and what came since.
  - The pages and the settings take folders from `RomLibrary.places`, which the last look on the worker filled, also the one downloads go to (`RommPlaces.folder`). Adding, taking out and the folder picker still ask the drive on the main thread.
  - `Problems` keeps the time of a crash in `running.json` (`ask`) until the player was asked. Godot keeps five logs, so after that many starts without an answer it is gone.
  - On a controller without buttons beside the screen, Menu leaves the Buttons step only when it is let go without View.
  - Several emulators go through `InstallQueue`. What failed is one message at the end, and "Go on" and "Try again" use the queue too, as `FlatpakInstall` drops a second request.
  - Folders from other programs (`program_folders.gd`) are read as text, never run, and come after the usual ones because downloads go to the first. With `UCHII_ROM_BASES` their settings are looked for in its first folder only.
  - A new key in `SettingsReset.STAYS` needs a place in `SetupReset` (`PARTS` or `KEPT`), or a test fails.
  - Not tried on a real handheld, nor on Windows: the clock from the registry, winget in a row, and the Buttons step there.
- Not built: music, ScreenScraper (needs a developer id for the app).
