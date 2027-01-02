# Plan: games from your own RomM server

Built for the version after 0.3.0, except the try on a handheld. Written 30 December 2026 from RomM 5.5.2's source, documents and bug reports, then checked against real servers with 5.0.0 and 5.5.2.

[RomM](https://github.com/rommapp/romm) is a server people run at home to keep their ROMs in order. With this, Uchii shows those games beside the ones on the device and fetches one when you want to play it. Saves came after that, off at first: see [Saves](#saves).

## What the player gets

- **Settings > Games and accounts** has a row "RomM". Scan the code, enter the server's address on the phone, approve there. No password is typed or kept.
- Games on the server are in the system pages, with a small cloud on the cover. A system that is only on the server gets a tile too.
- Choosing one shows its size and **Download**. The status bar counts along. After that it is a game like any other.
- **Remove download** in its menu frees the space. The save stays.
- Without the server everything works, with the list from last time.

## Decided

| Question | Answer |
|---|---|
| May Uchii add and delete game files? The README says it only reads them | Yes, but it deletes only what it downloaded itself, and only if the file has not changed since |
| Where do downloads go? | The first ROM folder found, else `~/ROMs`, and the player can change it |
| Oldest RomM version | 5.0, the first with pairing by code. Older ones get "Please update RomM" |
| Plain HTTP | Only for addresses at home, with one sentence about it. Anything else needs HTTPS, and there is no "skip the check" |

## Rules that must hold

1. Ask only for `platforms.read` and `roms.read`. More only when the player turns on what needs it: [saves](#saves) or [sending games](#sending-games).
2. Never follow a redirect with the token: Godot sends it along to the other host. Never log an address. Ask with `RommRequest`, not with Godot's `HTTPRequest`: on a thread that one cannot be ended while a server is silent, which stops the whole picture, and without a thread it takes a small piece per frame, so 700 games took more than ten seconds.
3. File names from the server are not trusted: no `/` or `\`, nothing called `..`, no control characters. A game with such a name is left out, and counted. A hidden file inside a game's folder, such as `.DS_Store`, is only passed over. A game that is itself hidden is left out.
4. Download into a hidden folder beside the target, check the size, and the MD5 where it is that of the file, then rename. Half a game never shows. A file that is there is never written over.
5. Match a server's game to a local file by system, exact name and size. A match never changes the local file.
6. Files are fetched one by one, not as RomM's zip: resuming is simple, and Godot would unpack a zip in memory.
7. Downloads wait while a game runs.
8. Unknown fields and platforms are passed over. RomM changes its answers in minor versions too.

## What real servers do

Tried with 714 invented games on 5.0.0 and 5.5.2. The same on both, unless it says otherwise.

- Pairing needs no login and no CSRF token: `auth/device/init` answers 201 with an 8-letter code, 600 seconds and an interval of 5. Until the player approves, `auth/device/token` answers 400 with `authorization_pending`, later 400 with `expired_token`. Any other POST without a login is refused for want of that token.
- The token has 68 characters, does not run out by itself (`expires_at` is null) and gets only the two rights asked for. 5.5 also says its `id`, needed to sign out; 5.0 does not.
- **A token that no longer works gives 403 on 5.0 and 401 on 5.5.**
- The player can also say no (`access_denied`), allow only one of the two rights, or give the key an end. Asking sooner than the interval gives `slow_down`.
- **Signing out:** with 5.5 a key can end itself, `DELETE /api/client-tokens/{id}`, without any further right. With 5.0 that is refused (403), so Uchii says where to delete it: in RomM under "Client API Tokens".
- A page of 250 games with their files is 650 to 780 KB. 5.5 refuses more than 1000 with 422.
- Files come one by one with their size, category and MD5, and `Range` gives 206 with the right part.
- **What changed:** `updated_after` leaves out the time itself, and times are whole seconds, so Uchii asks from a little before. A game whose file is lost comes with `missing_from_fs`, so that is told. **A game deleted in RomM is not told in any way**, but `GET /api/roms/identifiers` gives the numbers of all games (3 KB for 714) with the same right, so no whole look is needed for it. After a scan 5.0 calls every game changed, 5.5 only those that did.
- Without an order the list is sorted by name, so a new game moves the pages. `order_by=id` works on both.
- A game in a folder lists hidden files too, as category `game`. Files in `update` or `manual` have that category; those in other folders inside count as `game`.
- **Files:** the number in `/api/roms/{number}/files/content/{name}` decides, a wrong name still gives the file. They have an `ETag`, and `If-Range` with it gives 206 while the file is the same and 200 with all of it when it changed. Past the end is 416.
- **MD5:** for a zip it is that of what is inside, on both. For a gz it is of the file on 5.0 and of what is inside on 5.5. For everything else that was tried (smc, bin, cue, chd, iso) it is of the file. So Uchii compares it only for files that are not packed.
- A game of several discs has no `.m3u` unless the player made one. Without it each disc would show as a game, so Uchii writes one.
- Covers come without the key. Their address has a time with a space in it, `?ts=2026-12-29 21:46:36`.
- `platforms` has `slug`, `fs_slug` and `rom_count`. With these folder names slug and folder were equal; GameCube is `ngc`, Mega Drive `genesis`, 32X `sega32`.

## The pieces, in order

Each can be reviewed and tested by itself. The files are in `app/src/romm/`. **1 to 8 are built;** [NOTES.md](../NOTES.md) says how they work. Of 9 the servers are done: a 60 MB game was cut, went on after Uchii was killed, was played with a stand-in emulator and removed again, on 5.0.0 and 5.5.2. A handheld is not.

| # | Piece | Done when |
|---|---|---|
| 1 | `scripts/demo_romm.py`, a stand-in server with invented games. It can also cut a download, ignore `Range`, answer slowly, redirect, and send bad names | The tests can start it, and `UCHII_ROMM` points Uchii to it |
| 2 | `romm_api.gd`: every call, the version, the rules above | A redirect, a refusal, an old version and no answer each end in a clear state |
| 3 | `romm_pair.gd`, with the row in Accounts and the phone page | Pairing works, runs out after ten minutes, and "Remove" signs out |
| 4 | `romm_systems.gd` and `romm_library.gd`: names of systems, the list, what is here already | A large library loads 250 at a time without a stutter, and shows without the server |
| 5 | Cloud mark and the game's page, tiles for systems only on the server | Light and dark, 16:10 and 16:9 |
| 6 | `romm_download.gd`: one queue, resume, free space, stop | A download that is cut goes on where it was, and a full card is said before it starts |
| 7 | Remove download | Files from elsewhere, or changed ones, cannot be removed |
| 8 | README (privacy, "only reads"), the guide, changelog | |
| 9 | Once against a real RomM 5.0 and a current one, then on a handheld | |

Uchii's systems are found by RomM's names already. `sega32`, `sfam` and `new-nintendo-3ds` have entries of their own (`RommSystems.MORE`). Switch and PlayStation 3 games are in the list too: Uchii has no emulator for them, but the player can add one.

## Saves

Off at first. Built on 30 December 2026, tried with RomM 5.5.2 and RetroArch. With it, a game that RomM knows can be left on one device and gone on with on another: its own save, and the state that belongs to it. **No step may lose progress**, so every rule below is about that. It needs RomM 5.5: from there on a server keeps a history, and a second version beside the first when two devices disagree. RomM 5.0 has neither for states (one with the same name takes the place of the other), so older servers are told to update.

### What is asked of the server

Two more rights, `assets.read` and `assets.write`, and only when the player turns this on. Pairing gives the key a device of its own, so the rights for devices are not needed. A key from before goes on working for games.

| What | How |
|---|---|
| What is there | `GET /api/channels?rom_file_id=` (repeats for many games), each with its current snapshot |
| A first save | `POST /api/channels` with the label `default`, where RomM's own player and RetroArch's cloud put theirs too |
| Send | `POST /api/snapshots`: a manifest with hashes, the save, the state and its picture. `expected_current_id` is the snapshot ours was built on. If the server is further by now it answers 409 and keeps ours as a branch |
| Fetch | `GET /api/saves/{id}/content`, `/api/states/{id}/content`, `/api/screenshots/{id}/content` |
| Keep the other one | `PATCH /api/snapshots/{id}` with `is_pinned`: RomM clears away branches after 30 days, and all but the last 10 others |

`/api/sync/negotiate` is not used: it decides for us, and knows nothing of states.

### What is noted here

`user://romm/saves.json`, for each game (system and name of the file, as the save is called after that): the channel, the number of the snapshot we had last, and what the save and the state here were at that moment, as MD5. For a PlayStation 2 also the file of the memory card, and whether the player has deleted the save there. Also what was tried to send, whether something waits, and what is just getting its place. A clock is never asked: the times are only for the player to read, and each age is worked out with the clock that wrote it.

### What happens

"Here changed": the save or state is not what it was at the last time. "There changed": the channel has another current snapshot.

| Here | There | What Uchii does |
|---|---|---|
| same | same | Nothing |
| changed | same | Sends |
| same | changed | Copies aside what is here, then fetches |
| changed | changed | Asks. Whatever is chosen, the other one is kept, here and there |
| whatever, while a question is open | what the question is about | Asks again, until the player has answered. "Decide later" is no answer, nor is a new save here. Only when both are the same the question goes |
| whatever | the same content | Notes the number, nothing else |
| nothing, or only an empty save | something | Fetches |
| something | nothing yet | Sends |
| something, first time | something else | Asks |
| same | deleted | Leaves the one here alone, and does not send it again |
| changed | deleted | Sends, as something new was played |
| the same save, no state | the same save with a state | Fetches the state |
| something | a save of another kind of emulator | Leaves that alone and keeps ours in a channel beside it, called `Uchii` |
| something | only a state, without a save | Asks: ours would have to go |

It asks before a game starts, with a few seconds of patience, and sends after it ended. Nothing is sent, fetched or asked while a game runs.

### The rules

1. Copy first, then write. What comes is checked (size, MD5) in a folder of its own, then written beside its place under another name, and only then renamed. What is just getting its place is noted, and finished at the next start if Uchii was ended in the middle.
2. If the save here is not the one that was copied aside, something is writing to it: stop.
3. A state is sent only while `RomResume` says that it counts, and carries the MD5 of its save in its name. RomM hands states on to the next snapshot, also under a newer save: without that name an old state would throw the newer save away.
4. A state is taken only for the core that made it. The build of the core goes along as its version, but another build is fine: RetroArch refuses what does not fit.
5. Answers can get lost. What we tried to send is noted before, so our own save coming back is not taken for somebody else's.
6. Names, sizes and kinds from the server are not believed. The name here comes from the game here; from there only the ending is taken, if it is one we know.
7. A file of nothing but zeros or FF is no save: RetroArch writes one for a game that was only opened. The same goes for an empty memory card and for what Mupen64Plus-Next writes then. It never takes the place of a real one.
8. A state that is too large for the server, or for what stands in front of it, stays here, and the save goes without it.
9. What is wrong with one game never holds up the others: it is told once, and the round goes on.

**Your saves** in the settings shows how each game stands by the same table, without doing any of it: see "The list of saves" in [NOTES.md](../NOTES.md).

### Which games

Games on the device that RomM knows, by the same match as for the cloud mark (system, name, size), started in RetroArch, or in PCSX2 for PlayStation 2, with Uchii's settings.

| In | Out, and why |
|---|---|
| NES, SNES, N64, Game Boy, Game Boy Color, Game Boy Advance, Master System, Mega Drive, 32X, Game Gear | Dreamcast, Mega CD, Saturn: memory shared by all games |
| PlayStation, as each game has its own card. A card with saves of several games is left out | Neo Geo, arcade: saves in folders of the core |
| PlayStation 2, one game at a time off the shared card, see below | DS, 3DS, PSP, GameCube, Wii, Wii U: emulators of their own, mostly shared cards or folders |
| | Two games here with the same name: they share one save |
| | Disk games of the NES, and discs that are each a game of their own |

Master System, Mega Drive, 32X and Game Gear need the same core on both devices: Genesis Plus GX and PicoDrive write them differently.

### PlayStation 2

Built on 1 January 2027, tried with PCSX2 2.8.2 and RomM 5.5.2. All games share two memory cards of 8 MB, so a game's folders are taken off the card and put on another one (`ps2_image.gd`, `ps2_pack.gd`, `ps2_saves.gd`).

**What is sent** is a whole card of 8 MB, with the bytes for finding errors and only this game's folders on it, as `SINGLE` and `native`, with the emulator `pcsx2`. RomM's own library for saves, argosy-sigil, makes the same card to the last byte from the same save, so RomM's app Argosy and Uchii can take each other's. Its code was only read, not taken; ours follows Ross Ridge's description of the card.

**Whose a folder is** goes by the number of the disc: `BESLES-12345...` is of SLES-12345. PCSX2's log says the number when the game ran, and that counts most. Before that it is read from the disc, and for packed ones (chd, cso) RomM says it (`title_id`).

**What counts as the same save** is one word for the names and contents of the files. Times, the order of folders and where on the card something lies are left out, so a device that only played another game, or put the save on a card of its own, comes to the same word. The server knows only the MD5 of the whole card, so the word goes into the file's name. A card without it, from another app, is fetched and read before anything is decided.

**Writing a card**

1. Not while any PCSX2 runs, also one the player started alone. That is no fault, only later.
2. The game's save goes to the earlier ones, and the whole card to `user://earlier_cards`, where the last 3 of each card stay.
3. A changed copy is made in memory and read again from scratch: the tables add up, this game's folders are what came, and every other folder is the same to the last byte and in the same place.
4. The copy is written beside the card, read from the drive and compared, and noted.
5. Right before the last step PCSX2 and the card are looked at again. If the card is not the one that was read, it stays and the copy goes. Else the copy gets its name.

If Uchii ends before the last step, the next start does it, with the same questions. Windows takes the old card away before the new one gets its name. If it ends right there, or a virus scanner holds the copy, the copy is the only whole card:

- It is never thrown away or written over. Uchii tries for half a second, then copies it, and tries again when it starts, before every look at a PlayStation 2 save and before every PlayStation 2 game, also without a server (`Ps2Saves.mend`). If the copy itself is damaged, the last whole card from `earlier_cards` comes back.
- While it is away, no PlayStation 2 game starts by itself: PCSX2 would make an empty card, and the game would save on that. The player hears why, and can try again or start without it. The same goes for every game whose save waits for its place, and **Earlier saves** does not run over such a save.
- A card that is in its place but held by another program counts the same (`Ps2Saves.can_play`): PCSX2 would start without it.
- Nothing has to be noted for that, so a card that version 0.8.0 left like this comes back too, unless a game has saved on a new one since. Then the new one counts, and the copy stays in `earlier_cards` for good, as `was away <time>.ps2`. Nothing puts the two together.

| Case | What Uchii does |
|---|---|
| The card is full | Leaves it alone and says so |
| No card yet, or one no game has prepared | Makes one |
| A card, save or state that is there but cannot be read for a moment, as another program holds it | Never counts as missing or empty. Nothing is changed, and the save waits |
| Without the bytes for finding errors, kept as a folder, broken, with more files than any game makes, with worn out places, or cut short while a console wrote it | Leaves it alone. Only a card that adds up in every detail is ever changed |
| The save is on another card than last time, as the player chose one in PCSX2 | It can be years old, so it never counts as "changed here": if it is not the same, the player is asked. After another game it is passed over |
| The player deleted the save from the card | **Send and fetch now** leaves it on the server, or a full card would be full again. It comes when that game starts. It only counts as deleted if the card still has its name among the deleted ones (looked at before each start, as another game can take that place), or if it went while a game ran. A new card, another one or an older copy of it says no such thing, and then the save comes back |
| Deleted here, and begun anew without the server | The player is asked |
| The game's folders are on both cards | Leaves both alone: nobody knows which one counts |
| The player gave the game a card of its own, or turned a slot off for it, in PCSX2's settings for that game (`gamesettings`) | Stays out, and the list of saves says so. Settings there that name the same cards change nothing |
| Two games here are the same disc | Neither goes: both would claim one save |
| A second disc | Has a number of its own, and the game saves under that of the first. So the save goes with the first disc, also when it changed while the second ran. It is not fetched before the second disc starts |
| Another region of the game | Has another number, and so another save |
| A game that saves under the number of another, or under none | Stays out: its folders are not surely its own |
| A game that only reads the save of another | Not affected |
| The number of the disc is not known | Nothing goes until the game was started once |
| The server's card has no folder of this disc | Leaves both alone |

**The place where the game was closed** goes along with **Save states too**, as the state of the emulator `pcsx2`, about 20 MB. Never the player's own slots.

- It goes only while `Pcsx2State` says that it counts: nothing on the cards that could be this game's has changed since. That does not depend on whether the player starts there.
- A state does not hold the memory card, so it is only taken with the save it was made with. The card changes first. If that cannot be, the state stays away too. Once both are in place it is noted with the cards as they are then, so the same rule holds on this device. The place from before no longer fits the card, and is among the earlier saves.
- Its name says the form of the state, the disc and its CRC: `(pcsx2 9a590000 SLES-12345 0123ABCD)`. By PCSX2's own rule the first half of the form has to be the same, and the whole not newer. If it does not fit, only the save comes and the player hears why, without fetching 20 MB in vain. It still counts as a place that is there: one from here never goes on top of it by itself, not even when the save is the same on both. If the game goes on here from that same save, the player is asked. A new save made here after that goes up as usual, but not while a question about that place is open. Where the form here is not known yet, PCSX2 says no itself, and the game starts from its save.
- One of another disc is not taken. One that did not arrive whole changes nothing here.
- RomM knows a zip by what is in it and not by its MD5, and a state of PCSX2 is a zip packed with Zstandard. `pcsx2_zip.gd` reads it and comes to the same word.

### Earlier saves

Before anything is replaced it goes to `user://earlier`, for each game the last 8, and never fewer than 5 to make room. They are numbered, not sorted by time. **Saves > Earlier saves** in the menu of a game puts one back, and what was there is kept in turn. The one that is put back stays on the list, so for a while there can be 9: if it does not work out, nothing is lost.

What is here is copied with its state, also when **Save states too** is off. That only says what goes to the server, and the state does not fit the save that comes.

## Sending games

Built on 31 December 2026, tried with RomM 5.5.2. Off at first. A game goes to the server when the player chooses **Send to RomM**, and its save after it, by the rules above.

### What is asked of the server

| What | How | Right |
|---|---|---|
| Where the system is | `GET /api/platforms`. If it is missing, `POST /api/platforms` with our name for it, which RomM 5.5.2 knows for all 26 | `platforms.write` |
| Begin a file | `POST /api/roms/upload/start`: number of the system, size and number of pieces as headers, the name in the body, as a header only takes Latin letters | `roms.write` |
| Each piece | `PUT /api/roms/upload/{id}` with its number. All pieces but the last are `ceil(size / pieces)` bytes, 64 MB at most | `roms.write` |
| Make a file of them | `POST /api/roms/upload/{id}/complete` | `roms.write` |
| Let RomM find it | `POST /api/tasks/scan` for that system | `tasks.run`, which only admins have |

### What a real server does

- **A file that was sent is on its drive, but no game yet.** Only a scan makes it one. That took 8 to 15 seconds here. 409 means that a scan is on already, and it may be past our system, so ask again.
- A name that is taken is 400 with `already exists`, or 409 in the folder of a game. Nothing is ever written over, as Uchii never sends `overwrite`.
- `complete` forgets the upload first and then puts the file together. If its answer gets lost, asking again gives 404 although all went well. So what counts is only what the list says later.
- **Several files:** a new game can only be one file. Once a scan made it a game, more files can be sent for it with `rom_id`: RomM then turns it into a folder with its name. So the `.cue`, `.gdi` or `.m3u` goes first. These files show without another scan.
- Rights the player's account does not have are left out of the key without a word, so the answer to pairing says what is possible.
- **RomM finds saves by the content of a file.** If the server has the same ROM under another name, both share their saves, and Uchii asks which one to keep.

### Rules

1. The file here is only read. If it changes while it goes, that counts as a failure.
2. A game is there when RomM's list has every file of it with the right size, and not before. Only then does its save follow.
3. Each piece that arrived is noted in `user://romm/sending_now.json`, beside the queue in `sending.json`, so it goes on after a restart. RomM forgets an upload after a day; then it begins again.
4. After a 413 the pieces get smaller than 1 MB, as nginx takes no more unless told.
5. Without the right to start a scan, Uchii says so once and finds the game with its usual looks.

## Later

1. Collections, descriptions, play time, and BIOS files from the player's own server that match our list.
2. Saves in folders, and the memory cards of GameCube, Dreamcast and the others that all games share. PCSX2's cards that are folders.
