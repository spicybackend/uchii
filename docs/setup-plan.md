# First setup: the plan

**Decided by Jordane, 2 January 2027:** A for the first time, the page of B for running it again. The two questions on the last page are off at first. He looks at the wording of the whole app separately.
Drawings: `design/setup/setup.pen`, made by `build.js` beside it. All names and numbers in them are made up, except the sizes of the two emulators (Flathub, 2 January 2027).

## What it is for

Today Uchii opens on the home screen and looks for games. Nothing tells a new player that an emulator is missing, which button opens the quick settings, or that accounts exist.

The setup should take a minute, ask only what Uchii cannot find out, and be safe to skip at any point.

## The three flows

| | A Step by step | B One page | C Home first |
|---|---|---|---|
| What happens | Hello, then up to five short steps, then Ready | Hello, then one page with everything filled in | The home screen at once, with a tile for what is left |
| Presses if everything is right | 7, or 6 without missing emulators | 2 | 0 |
| For | The player sees and learns each thing once | Fastest, and nothing is hidden | No wait at all, questions come when they matter |
| Against | The longest | Easy to start without reading, so the quick settings button is missed | Setup may never be finished, and the most places to build |

**Picked:** A for the first time, and the page of B for running it again. Both open the same five parts, so each part is built once.

## The steps, and why in this order

Looking for games starts before the first screen shows and goes on behind it, so there is no page that only waits.

1. **Hello.** One press tells which button confirms, which controller it is and whose signs to show. It has to be first, as every later hint depends on it. Touch, mouse and keyboard work too. **Menu** skips, because nobody knows yet which button goes back.
2. **Games.** Proof that it works. Stores on or off, ROM folders, folders whose files do not say their system, and RomM for those whose games are on a server.
3. **Emulators.** Only when a game needs one that is not here. One press installs all of them, in the background. This helps most, and comes early so that the downloads run during the other steps.
4. **Look.** Light and dark, accent, size of the tiles, clock, sounds. The whole screen changes at once.
5. **Buttons.** The one that opens the quick settings, to be tried on the spot, with the same choices as in the settings. With a keyboard only it is the key.
6. **Accounts.** Last, as it needs a phone and can wait. One code for all three.
7. **Ready.** Three buttons to remember, two questions that need a clear yes, and the guides.

**Moved, compared with the first idea:** the confirm button goes before everything, missing emulators get a step of their own, and RomM can also be reached from Games.

**Left out on purpose:** messages, trailers, borders, shortcuts in emulated games, Wii controllers, pausing, saves on RomM. Their defaults suit most players, and each makes sense only once it is met.

## Rules

- Every step opens with its answers filled in and the ring on **Next**.
- A step with nothing to ask is left out: no Emulators without ROMs, no handheld drawing on a PC.
- A choice counts at once, as in the settings. Skipping, closing Uchii or an empty battery loses nothing, and the next start goes on at the same step.
- Nothing goes online, is installed, or changes something outside Uchii without a press that says so.
- Nothing waits for the search. Late finds, such as a slow card, are added to the numbers while the step is open.

## What is found, and what should be

"Now" is what the code does today. Everything in the last column is new.

| What | Now | To add |
|---|---|---|
| Stores | Steam, Epic Games, Heroic, Xbox app | Nothing |
| ROM folders | `Emulation/roms`, `retrodeck/roms` and `roms`, in the home folder and on each drive | The folder that EmuDeck, RetroDECK and ES-DE have in their own settings. `RetroBat/roms` on Windows |
| BIOS folders | `Emulation/bios`, `retrodeck/bios` | The same settings, `RetroBat/bios`, and a `bios` folder beside each ROM folder |
| Emulators | The seven Uchii knows, as a program, AppImage or Flatpak | Which of them the games here need, and one list to install them from |
| Settings an emulator had before | Kept and used (`Emulators.uses_ours`) | Say so in the Emulators step, with the choice |
| Handheld and its buttons | InputPlumber, and the model | Nothing |
| Confirm button, signs | The bottom button, signs by controller | The press on Hello |
| Clock | Always 12-hour | What the system uses, for new players only |

Where those programs keep the folder:

| Program | File | Key |
|---|---|---|
| EmuDeck | `~/.config/EmuDeck/settings.sh`, older ones `~/emudeck/settings.sh` | `romsPath`, `biosPath` |
| RetroDECK | `~/.var/app/net.retrodeck.retrodeck/config/retrodeck/retrodeck.json`, older ones `retrodeck.cfg` | `paths.roms_path`, `paths.bios_path` |
| ES-DE | `~/ES-DE/settings/es_settings.xml` | `ROMDirectory` |

Read in the source of EmuDeck and RetroDECK and in the guides of ES-DE and RetroBat on 2 January 2027, not tried with an installation. These files are read as text and never run. A folder counts only if it exists. Nobody's whole drive is searched: that is slow on a card, and finds files that are no games.

## What is chosen at first

| Setting | First value | Why |
|---|---|---|
| Stores and folders found | On | That is what Uchii is for |
| Missing emulators | Ticked, not installed until the press | The press names the number |
| Emulator used before | The player's own settings | Its saves belong to them |
| Light and dark | By time | As now |
| Accent, tiles, sounds | Pool blue, usual size, on | As now |
| Quick settings button in games | Uchii's | As now |
| Which button that is | The usual one of the handheld, or View + Menu | As now |
| Open with Game Mode | Off | Changes how the device starts |
| Tell about new versions | Off | The privacy guide promises to ask first |

## Running it again

**Settings > Help and about > Set up Uchii again** opens the page of B, filled with how things are now.

- **One part:** choose it and change it. Opening a part changes nothing.
- **Go through all of it:** the steps of A, with the present values.
- **Start fresh:** look, controls, sounds and messages go back to how they were. The home screen, added folders and accounts only if ticked. Games, saves, emulators with their settings, chosen artwork and play time always stay.

## For building

- **Who is new:** the data folder is empty but for logs and shaders. Any file of a player counts, also one that is held or cannot be read. Players who update never see the setup by themselves.
- **The home screen must wait.** `_note_new_games` in `main.gd` fixes the place of every tile as soon as games are found. During the setup that would leave gaps for a store that is then turned off. So it happens at the end.
- **Installing needs a queue.** `FlatpakInstall` takes one at a time and drops a second request. One that fails must not stop the others.
- **On Windows** winget tells no size and has no working Dolphin, so that row leads to its page. Some installers ask for permission.
- **Start fresh** is `SettingsReset.ALL` plus the ticked parts. Stores that are turned off go with the home screen, and what the RomM server is used for goes with the accounts, though the reset in the settings takes both. Each of them needs a check that the others stay.
- The crash question (`look_back`) waits until the setup is over.
- The accounts page can be used as it is: one code already leads to all three.

## Built differently

- The Emulators step also shows when only a BIOS file is missing.
- The covers on the Games step give way when there are more folders than fit beside them.
- The Buttons step says so when another one was pressed.
- The accounts share their work with the accounts page (`AccountsDesk`), but not its layout.
- Without a controller, Hello asks for Enter.
- Stop in Activity stops all emulators that wait, as one line stands for all of them.
- On Linux no size shows until Flathub is there, as it is only added with the press.
- The preview on the Look step is the real home screen, not a drawing.
